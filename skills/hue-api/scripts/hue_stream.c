/*
 * hue_stream — минимальный DTLS-клиент для Hue Entertainment streaming (HueStream v2).
 *
 * Зачем: `openssl s_client` читает stdin кусками и склеивает несколько кадров в одну
 * DTLS-запись, из-за чего sendmsg падает с EMSGSIZE ("Message too long", errno 90), и
 * ничего не доходит. Здесь каждый кадр отправляется отдельным SSL_write.
 *
 * Сборка (нужен libssl-dev):
 *   cc -O2 -o hue_stream hue_stream.c -lssl -lcrypto -lm
 *
 * Запуск:
 *   ./hue_stream <bridge-ip> <application-id> <clientkey-hex> <area-uuid> \
 *                [seconds] [fps] [change-hz] [hue]
 *
 * Перед запуском зону надо открыть через REST:
 *   PUT /clip/v2/resource/entertainment_configuration/<area> {"action":"start"}
 *
 * Формат кадра (HueStream v2): "HueStream", 0x02 0x00, sequence, 0x00 0x00,
 * color space (0 = RGB), 0x00, 36-байтовый UUID зоны, затем по 7 байт на канал:
 * channel_id + R,G,B (big-endian uint16).
 */
#define _POSIX_C_SOURCE 200809L

#include <arpa/inet.h>
#include <errno.h>
#include <math.h>
#include <netinet/in.h>
#include <openssl/err.h>
#include <openssl/ssl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

#define DTLS_PORT 2100
#define AREA_LEN 36
#define HEADER_LEN 52
#define CHANNEL_LEN 7
#define MAX_CHANNELS 20

static void die(const char* message)
{
    fprintf(stderr, "hue_stream: %s\n", message);
    exit(1);
}

static void die_ssl(const char* message)
{
    unsigned long code = ERR_get_error();
    char buffer[256] = {0};
    ERR_error_string_n(code, buffer, sizeof(buffer));
    fprintf(stderr, "hue_stream: %s: %s\n", message, buffer);
    exit(1);
}

static unsigned int psk_client_callback(SSL* ssl, const char* hint, char* identity, unsigned int max_identity_len,
                                        unsigned char* psk, unsigned int max_psk_len)
{
    (void)hint;
    const char* id = (const char*)SSL_get_app_data(ssl);
    size_t id_len   = strlen(id);
    if (id_len + 1 > max_identity_len) {
        return 0;
    }
    memcpy(identity, id, id_len);
    identity[id_len] = '\0';

    /* psk передаётся через ex_data контекста: см. main() */
    unsigned char* key = (unsigned char*)SSL_CTX_get_app_data(SSL_get_SSL_CTX(ssl));
    size_t key_len     = 16;
    if (key_len > max_psk_len) {
        return 0;
    }
    memcpy(psk, key, key_len);
    return (unsigned int)key_len;
}

static void hsv_to_rgb(double h, double s, double v, double* r, double* g, double* b)
{
    double c = s * v;
    double x = c * (1.0 - fabs(fmod(h * 6.0, 2.0) - 1.0));
    double m = v - c;
    double rr = 0, gg = 0, bb = 0;

    if (h < 1.0 / 6.0) {
        rr = c; gg = x;
    }
    else if (h < 2.0 / 6.0) {
        rr = x; gg = c;
    }
    else if (h < 3.0 / 6.0) {
        gg = c; bb = x;
    }
    else if (h < 4.0 / 6.0) {
        gg = x; bb = c;
    }
    else if (h < 5.0 / 6.0) {
        rr = x; bb = c;
    }
    else {
        rr = c; bb = x;
    }

    *r = rr + m;
    *g = gg + m;
    *b = bb + m;
}

static void put_u16(unsigned char* out, unsigned int value)
{
    out[0] = (unsigned char)((value >> 8) & 0xFF);
    out[1] = (unsigned char)(value & 0xFF);
}

static size_t build_frame(unsigned char* frame, const char* area, unsigned char sequence, int channels,
                          const double* rgb)
{
    memcpy(frame, "HueStream", 9);
    frame[9]  = 0x02; /* version major */
    frame[10] = 0x00; /* version minor */
    frame[11] = sequence;
    frame[12] = 0x00;
    frame[13] = 0x00;
    frame[14] = 0x00; /* color space: RGB */
    frame[15] = 0x00;
    memcpy(frame + 16, area, AREA_LEN);

    size_t offset = HEADER_LEN;
    for (int channel = 0; channel < channels; ++channel) {
        frame[offset] = (unsigned char)channel;
        const double* color = rgb + channel * 3;
        put_u16(frame + offset + 1, (unsigned int)(color[0] * 65535.0));
        put_u16(frame + offset + 3, (unsigned int)(color[1] * 65535.0));
        put_u16(frame + offset + 5, (unsigned int)(color[2] * 65535.0));
        offset += CHANNEL_LEN;
    }
    return offset;
}

int main(int argc, char** argv)
{
    if (argc < 5) {
        fprintf(stderr,
                "usage: %s <bridge-ip> <application-id> <clientkey-hex> <area-uuid> "
                "[seconds] [fps] [change-hz] [hue]\n",
                argv[0]);
        return 2;
    }

    const char* host       = argv[1];
    const char* identity   = argv[2];
    const char* psk_hex    = argv[3];
    const char* area       = argv[4];
    double seconds         = argc > 5 ? atof(argv[5]) : 10.0;
    double fps             = argc > 6 ? atof(argv[6]) : 50.0;
    double change_hz       = argc > 7 ? atof(argv[7]) : 12.0;
    double hue             = argc > 8 ? atof(argv[8]) : 0.55;

    if (strlen(psk_hex) != 32) {
        die("clientkey должен быть 32 hex-символа");
    }
    if (strlen(area) != AREA_LEN) {
        die("area uuid должен быть 36 символов");
    }

    unsigned char psk[16];
    for (int i = 0; i < 16; ++i) {
        char pair[3] = {psk_hex[i * 2], psk_hex[i * 2 + 1], 0};
        char* end    = NULL;
        long value   = strtol(pair, &end, 16);
        if (!end || *end != '\0') {
            die("clientkey должен быть hex");
        }
        psk[i] = (unsigned char)value;
    }

    struct sockaddr_in address = {0};
    address.sin_family  = AF_INET;
    address.sin_port    = htons(DTLS_PORT);
    if (inet_pton(AF_INET, host, &address.sin_addr) != 1) {
        die("неверный IP бриджа");
    }

    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) {
        die("socket() failed");
    }
    if (connect(fd, (struct sockaddr*)&address, sizeof(address)) < 0) {
        die("connect() failed");
    }
    struct timeval timeout = {2, 0};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));

    SSL_CTX* ctx = SSL_CTX_new(DTLS_client_method());
    if (!ctx) {
        die_ssl("SSL_CTX_new");
    }
    SSL_CTX_set_min_proto_version(ctx, DTLS1_2_VERSION);
    SSL_CTX_set_cipher_list(ctx, "PSK-AES128-GCM-SHA256");
    SSL_CTX_set_psk_client_callback(ctx, psk_client_callback);
    SSL_CTX_set_app_data(ctx, psk);

    SSL* ssl = SSL_new(ctx);
    if (!ssl) {
        die_ssl("SSL_new");
    }
    SSL_set_app_data(ssl, (void*)identity);

    BIO* bio = BIO_new_dgram(fd, BIO_NOCLOSE);
    BIO_ctrl(bio, BIO_CTRL_DGRAM_SET_CONNECTED, 0, &address);
    SSL_set_bio(ssl, bio, bio);
    SSL_set_connect_state(ssl);

    if (SSL_connect(ssl) <= 0) {
        die_ssl("DTLS handshake");
    }
    fprintf(stderr, "hue_stream: DTLS ok, cipher %s\n", SSL_get_cipher_name(ssl));

    const int channels       = 2;
    const size_t frame_len   = HEADER_LEN + (size_t)CHANNEL_LEN * channels;
    unsigned char frame[HEADER_LEN + (size_t)CHANNEL_LEN * MAX_CHANNELS];
    const double interval    = 1.0 / (fps > 0 ? fps : 50.0);
    const double change_step = change_hz > 0 ? 1.0 / (change_hz * fps) : 1.0;
    const int frames         = (int)(seconds * fps);

    struct timespec start;
    clock_gettime(CLOCK_MONOTONIC, &start);

    for (int index = 0; index < frames; ++index) {
        const double phase = index * change_step;
        double level       = 0.55 + 0.45 * sin(phase * 6.2831853);
        double rgb[6];
        for (int channel = 0; channel < channels; ++channel) {
            double ch_hue = fmod(hue + phase * 0.2 + channel * 0.05 + 1.0, 1.0);
            hsv_to_rgb(ch_hue, 0.85, level, &rgb[channel * 3], &rgb[channel * 3 + 1], &rgb[channel * 3 + 2]);
        }

        const size_t built = build_frame(frame, area, (unsigned char)index, channels, rgb);
        const int written  = SSL_write(ssl, frame, (int)built);
        if (written != (int)built) {
            die_ssl("SSL_write");
        }

        struct timespec now;
        clock_gettime(CLOCK_MONOTONIC, &now);
        const double elapsed   = (now.tv_sec - start.tv_sec) + (now.tv_nsec - start.tv_nsec) / 1e9;
        const double next_time = (index + 1) * interval;
        if (next_time > elapsed) {
            struct timespec sleep_for;
            const double delay = next_time - elapsed;
            sleep_for.tv_sec   = (time_t)delay;
            sleep_for.tv_nsec  = (long)((delay - (double)sleep_for.tv_sec) * 1e9);
            nanosleep(&sleep_for, NULL);
        }
    }

    fprintf(stderr, "hue_stream: отправлено %d кадров по %zu байт\n", frames, frame_len);
    SSL_shutdown(ssl);
    SSL_free(ssl);
    SSL_CTX_free(ctx);
    close(fd);
    return 0;
}
