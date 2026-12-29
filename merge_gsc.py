#!/usr/bin/env python3
"""Combine the repository's GSC sources into T5_Rejoin_Sync.gsc."""

##    self.score = 500000;
##    self EnableInvulnerability(); 

from pathlib import Path
import hashlib
import re


ROOT = Path(__file__).resolve().parent
SOURCE_ROOT = ROOT / "scripts"
OUTPUT = ROOT / "T5_Rejoin_Sync.gsc"
CHECKSUM_OUTPUT = ROOT / "SHA256SUMS.txt"
UNAVAILABLE_RAW_INCLUDES = {
    "maps\\_zombiemode_utility",
    "maps\\_zombiemode_claymore",
}
DYNAMIC_FUNCTIONS = {
    r"maps\_zombiemode_perks::give_perk": (
        "maps/_zombiemode_perks",
        "give_perk",
    ),
    r"maps\_zombiemode_score::add_to_player_score": (
        "maps/_zombiemode_score",
        "add_to_player_score",
    ),
    r"maps\_zombiemode_weap_cymbal_monkey::player_give_cymbal_monkey": (
        "maps/_zombiemode_weap_cymbal_monkey",
        "player_give_cymbal_monkey",
    ),
    r"maps\_zombiemode_claymore::claymore_setup": (
        "maps/_zombiemode_claymore",
        "claymore_setup",
    ),
}
INCLUDE_PATTERN = re.compile(
    r"^\s*#include\s+([^;\s]+)\s*;\s*(?://.*)?$", re.IGNORECASE
)


def gsc_module_path(path):
    """Return a GSC source path in namespace form, without its extension."""
    return path.relative_to(ROOT).with_suffix("").as_posix().replace("/", "\\")


def normalize_gsc_path(path):
    normalized = path.replace("/", "\\").casefold()
    if normalized.endswith(".gsc"):
        normalized = normalized[:-4]
    return normalized


def replace_internal_namespaces(source, modules):
    if not modules:
        return source

    alternatives = "|".join(
        re.escape(module) for module in sorted(modules, key=len, reverse=True)
    )
    namespace_pattern = re.compile(
        rf"(?<![A-Za-z0-9_])(?:{alternatives})::", re.IGNORECASE
    )
    dynamic_pattern = re.compile(
        r"(?<![A-Za-z0-9_])(?:"
        + "|".join(re.escape(name) for name in sorted(DYNAMIC_FUNCTIONS, key=len, reverse=True))
        + r")(?=\s*\()",
        re.IGNORECASE,
    )
    dynamic_replacements = {
        name.casefold(): f'[[ getfunction("{module}", "{function}") ]]'
        for name, (module, function) in DYNAMIC_FUNCTIONS.items()
    }

    output = []
    index = 0
    state = "code"
    while index < len(source):
        char = source[index]
        next_char = source[index + 1] if index + 1 < len(source) else ""

        if state == "code":
            if char == "/" and next_char == "/":
                output.append("//")
                index += 2
                state = "line_comment"
                continue
            if char == "/" and next_char == "*":
                output.append("/*")
                index += 2
                state = "block_comment"
                continue
            if char == '"':
                output.append(char)
                index += 1
                state = "string"
                continue

            match = dynamic_pattern.match(source, index)
            if match:
                output.append(dynamic_replacements[match.group().casefold()])
                index = match.end()
                continue

            match = namespace_pattern.match(source, index)
            if match:
                output.append("")
                index = match.end()
                continue

        elif state == "line_comment":
            if char == "\n":
                state = "code"
        elif state == "block_comment":
            if char == "*" and next_char == "/":
                output.append("*/")
                index += 2
                state = "code"
                continue
        elif state == "string":
            if char == "\\" and next_char:
                output.append(source[index : index + 2])
                index += 2
                continue
            if char == '"':
                state = "code"

        output.append(char)
        index += 1

    return "".join(output)


def main():
    source_files = sorted(SOURCE_ROOT.rglob("*.gsc"))
    if not source_files:
        raise SystemExit(f"No .gsc files found under {SOURCE_ROOT}")

    modules = {gsc_module_path(path).casefold() for path in source_files}
    external_includes = []
    seen_includes = set()
    source_bodies = []

    for path in sorted(source_files, key=lambda item: (item.name != "main.gsc", str(item).casefold())):
        source = path.read_text(encoding="utf-8-sig")
        body_lines = []

        for line in source.splitlines():
            include_match = INCLUDE_PATTERN.match(line)
            if include_match:
                include = include_match.group(1)
                normalized = normalize_gsc_path(include)
                if normalized in modules:
                    continue
                if normalized in UNAVAILABLE_RAW_INCLUDES:
                    continue
                if normalized not in seen_includes:
                    external_includes.append(line.strip())
                    seen_includes.add(normalized)
                continue
            body_lines.append(line)

        body = replace_internal_namespaces("\n".join(body_lines), modules).strip()
        if body:
            relative_path = path.relative_to(ROOT).as_posix()
            source_bodies.append(f"// ---- Source: {relative_path} ----\n\n{body}")

    combined = "\n".join(external_includes)
    if combined:
        combined += "\n\n"
    combined += "\n\n".join(source_bodies) + "\n"
    with OUTPUT.open("w", encoding="utf-8", newline="\n") as output_file:
        output_file.write(combined)

    checksum = hashlib.sha256(OUTPUT.read_bytes()).hexdigest()
    with CHECKSUM_OUTPUT.open("w", encoding="ascii", newline="\n") as checksum_file:
        checksum_file.write(f"{checksum}  {OUTPUT.name}\n")

    print(f"Generated {OUTPUT.name} from {len(source_files)} GSC files.")
    print(f"Generated {CHECKSUM_OUTPUT.name}.")


if __name__ == "__main__":
    main()
