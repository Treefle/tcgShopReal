import argparse
import os
import re

CARDS_DIR = os.path.join("resources", "cards")

ID_RE = re.compile(r'^card_id\s*=\s*"([^"]+)"', re.MULTILINE)
NAME_RE = re.compile(r'^card_name\s*=\s*"([^"]+)"', re.MULTILINE)


def to_snake_case(value: str) -> str:
    value = value.strip().lower()
    value = re.sub(r"[^a-z0-9]+", "_", value)
    value = re.sub(r"_+", "_", value)
    return value.strip("_")


def get_card_meta(path: str) -> tuple[str, str] | None:
    try:
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()
    except OSError:
        return None

    id_match = ID_RE.search(content)
    name_match = NAME_RE.search(content)
    if not id_match or not name_match:
        return None

    return id_match.group(1), name_match.group(1)


def main() -> int:
    parser = argparse.ArgumentParser(description="Rename card .tres files to {id}_{name}.tres")
    parser.add_argument("--apply", action="store_true", help="Perform renames")
    args = parser.parse_args()

    if not os.path.isdir(CARDS_DIR):
        print(f"Cards directory not found: {CARDS_DIR}")
        return 1

    files = [f for f in os.listdir(CARDS_DIR) if f.endswith(".tres")]
    renamed = 0
    skipped = 0
    conflicts = 0
    missing_meta = 0

    for file_name in sorted(files):
        src_path = os.path.join(CARDS_DIR, file_name)
        meta = get_card_meta(src_path)
        if not meta:
            missing_meta += 1
            print(f"[skip] missing card_id/card_name: {file_name}")
            continue

        card_id, card_name = meta
        snake = to_snake_case(card_name)
        if not snake:
            missing_meta += 1
            print(f"[skip] empty card_name: {file_name}")
            continue

        target_name = f"{card_id}_{snake}.tres"
        if target_name == file_name:
            skipped += 1
            continue

        dst_path = os.path.join(CARDS_DIR, target_name)
        if os.path.exists(dst_path):
            conflicts += 1
            print(f"[conflict] {file_name} -> {target_name} (target exists)")
            continue

        if args.apply:
            os.rename(src_path, dst_path)
            print(f"[renamed] {file_name} -> {target_name}")
        else:
            print(f"[plan] {file_name} -> {target_name}")
        renamed += 1

    print(
        "Done. Planned/renamed: %d, Skipped: %d, Conflicts: %d, Missing meta: %d"
        % (renamed, skipped, conflicts, missing_meta)
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
