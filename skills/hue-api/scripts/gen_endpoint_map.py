#!/usr/bin/env python3
"""Строит карту эндпоинтов Hue CLIP API из OpenAPI-спеки (OpenHue).

На вход — каталог со спекой (там, где лежит `src/main.yaml`), на выходе:

    references/endpoints.json    машиночитаемый список операций
    references/endpoint-map.md   компактная таблица для чтения агентом

Запуск:

    python3 scripts/gen_endpoint_map.py --spec /path/to/openhue-api

Требуется PyYAML (`pip install pyyaml` или `apt install python3-yaml`).
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

import yaml

HTTP_METHODS = ("get", "post", "put", "patch", "delete")


def load_yaml(path: Path) -> Any:
    with path.open(encoding="utf-8") as handle:
        return yaml.safe_load(handle) or {}


def split_ref(ref: str) -> tuple[str, str]:
    file_part, _, pointer = ref.partition("#")
    return file_part, pointer.lstrip("/")


def resolve_pointer(document: Any, pointer: str) -> Any:
    node = document
    for part in [p for p in pointer.split("/") if p]:
        if isinstance(node, list):
            node = node[int(part)]
        else:
            node = node[part]
    return node


def deref(node: Any, base_dir: Path, depth: int = 0) -> Any:
    """Разворачивает один уровень $ref (файл или файл#/pointer)."""
    if depth > 6 or not isinstance(node, dict) or "$ref" not in node:
        return node
    file_part, pointer = split_ref(node["$ref"])
    target = (base_dir / file_part).resolve()
    document = load_yaml(target)
    resolved = resolve_pointer(document, pointer) if pointer else document
    return deref(resolved, target.parent, depth + 1)


def normalise_name(name: Any) -> str:
    if isinstance(name, bool):
        return "on" if name else "off"
    return str(name)


def collect_properties(schema: Any, base_dir: Path, depth: int = 0) -> list[str]:
    """Собирает имена верхнеуровневых полей схемы, разворачивая allOf/oneOf и $ref."""
    if depth > 6 or not isinstance(schema, dict):
        return []
    if "$ref" in schema:
        return collect_properties(deref(schema, base_dir, depth), base_dir, depth + 1)

    names: list[str] = []
    properties = schema.get("properties") or {}
    # PyYAML трактует YAML 1.1 ключи вроде `on`/`off` как bool — возвращаем имена как есть
    names.extend(normalise_name(key) for key in properties.keys())
    for combinator in ("allOf", "oneOf", "anyOf"):
        for entry in schema.get(combinator) or []:
            for name in collect_properties(entry, base_dir, depth + 1):
                if name not in names:
                    names.append(name)
    return names


def iter_operations(main: dict, base_dir: Path):
    for path, path_item in (main.get("paths") or {}).items():
        item = deref(path_item, base_dir)
        for method in HTTP_METHODS:
            operation = item.get(method)
            if not operation:
                continue
            yield path, method, operation, item


def build_entry(path: str, method: str, operation: dict, item: dict, operation_dir: Path) -> dict:
    entry: dict[str, Any] = {
        "method": method.upper(),
        "path": path,
        "operationId": operation.get("operationId"),
        "summary": (operation.get("summary") or "").strip(),
        "tags": operation.get("tags") or [],
    }

    path_params = []
    query_params = []
    for parameter in (item.get("parameters") or []) + (operation.get("parameters") or []):
        parameter = deref(parameter, operation_dir)
        kind = parameter.get("in")
        if kind == "path":
            path_params.append(parameter.get("name"))
        elif kind == "query":
            query_params.append(parameter.get("name"))
    if path_params:
        entry["pathParams"] = path_params
    if query_params:
        entry["queryParams"] = query_params

    body = (operation.get("requestBody") or {}).get("content", {}).get("application/json")
    if body:
        entry["body"] = collect_properties(body.get("schema") or {}, operation_dir)

    responses = operation.get("responses") or {}
    success = sorted(code for code in responses if str(code).startswith("2"))
    if success:
        entry["success"] = [str(code) for code in success]

    return entry


def resource_group(path: str) -> str:
    if path.startswith("/clip/v2/resource/"):
        return path.split("/")[4].split("{")[0] or "resource"
    if path == "/clip/v2/resource":
        return "(all resources)"
    if path.startswith("/eventstream"):
        return "eventstream"
    if path.startswith("/api"):
        return "auth"
    return path.strip("/")


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Hue CLIP endpoint map from OpenAPI spec")
    parser.add_argument("--spec", required=True, help="path to the openhue-api checkout")
    parser.add_argument("--out", default=None, help="output directory (default: ../references)")
    args = parser.parse_args()

    spec_root = Path(args.spec).resolve()
    main_yaml = spec_root / "src" / "main.yaml"
    if not main_yaml.exists():
        raise SystemExit(f"не найден {main_yaml}")

    out_dir = Path(args.out).resolve() if args.out else Path(__file__).resolve().parent.parent / "references"
    out_dir.mkdir(parents=True, exist_ok=True)

    main_doc = load_yaml(main_yaml)
    src_dir = main_yaml.parent

    entries = []
    for path, method, operation, item in iter_operations(main_doc, src_dir):
        # операции лежат в файле, на который ссылается путь; $ref внутри — относительно него
        file_part, _ = split_ref((main_doc["paths"][path] or {}).get("$ref", ""))
        operation_dir = (src_dir / file_part).resolve().parent if file_part else src_dir
        entries.append(build_entry(path, method, operation, item, operation_dir))

    entries.sort(key=lambda entry: (resource_group(entry["path"]), entry["path"], entry["method"]))

    (out_dir / "endpoints.json").write_text(
        json.dumps({"source": main_doc.get("info", {}).get("title"), "operations": entries},
                   ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    info = main_doc.get("info") or {}
    lines = [
        "# Карта эндпоинтов Hue CLIP API",
        "",
        f"Источник: {info.get('title', 'Hue CLIP API')} {info.get('version', '')} "
        "(OpenHue OpenAPI spec).",
        f"Операций: {len(entries)}. Сгенерировано скриптом `scripts/gen_endpoint_map.py`;",
        "машиночитаемая версия — `references/endpoints.json`.",
        "",
        "Все пути v2 требуют заголовок `hue-application-key` и `https://<bridge>`.",
        "Протокол стриминга (DTLS) в REST-спеке отсутствует — см. `references/streaming.md`.",
        "",
    ]

    current_group = None
    for entry in entries:
        group = resource_group(entry["path"])
        if group != current_group:
            lines.extend(["", f"## {group}", "", "| Метод | Путь | operationId | Что делает | Тело запроса |", "|---|---|---|---|---|"])
            current_group = group
        body = ", ".join(entry.get("body", [])) or "—"
        summary = (entry.get("summary") or "").replace("|", "\\|")
        lines.append(f"| {entry['method']} | `{entry['path']}` | `{entry.get('operationId')}` | {summary} | {body} |")

    (out_dir / "endpoint-map.md").write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"операций: {len(entries)}; записано в {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
