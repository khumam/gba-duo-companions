"""A small YAML subset for scenarios.yaml: block maps and lists, inline {} and [], scalars, # comments.

Not supported (raise YamlError): tab indentation, anchors, multi-line scalars, multiple documents.
"""
from __future__ import annotations

import re

_INT = re.compile(r"^[-+]?(0[xX][0-9a-fA-F]+|\d+)$")


class YamlError(Exception):
    def __init__(self, line: int, message: str):
        super().__init__(f"line {line}: {message}")
        self.line = line


def _strip_comment(s: str) -> str:
    quote = None
    for i, ch in enumerate(s):
        if quote:
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch == "#" and (i == 0 or s[i - 1] in " \t"):
            return s[:i]
    return s


def _prepare(text: str) -> list[tuple[int, str, int]]:
    out = []
    for no, raw in enumerate(text.splitlines(), 1):
        body = _strip_comment(raw).rstrip()
        if not body.strip():
            continue
        lead = len(body) - len(body.lstrip(" \t"))
        if "\t" in body[:lead]:
            raise YamlError(no, "tab in indentation")
        out.append((lead, body.strip(), no))
    return out


def _unquote(s: str) -> str:
    if len(s) >= 2 and s[0] == s[-1] and s[0] in "'\"":
        inner = s[1:-1]
        return inner.replace('\\"', '"').replace("\\\\", "\\") if s[0] == '"' else inner.replace("''", "'")
    return s


def _scalar(s: str):
    s = s.strip()
    if s and s[0] in "'\"":
        return _unquote(s)
    if s in ("true", "True"):
        return True
    if s in ("false", "False"):
        return False
    if s in ("null", "~", ""):
        return None
    if _INT.match(s):
        return int(s, 0)
    return s


def _flow(s: str, pos: int, no: int):
    n = len(s)

    def skip(p):
        while p < n and s[p] in " ":
            p += 1
        return p

    def item(p, stops):
        p = skip(p)
        if p >= n:
            raise YamlError(no, "unterminated inline collection")
        if s[p] == "{":
            return _flow(s, p, no)
        if s[p] == "[":
            return _flow(s, p, no)
        if s[p] in "'\"":
            q = s[p]
            e = p + 1
            while e < n and s[e] != q:
                e += 2 if s[e] == "\\" and q == '"' else 1
            if e >= n:
                raise YamlError(no, "unterminated quote")
            return _unquote(s[p:e + 1]), e + 1
        e = p
        while e < n and s[e] not in stops:
            e += 1
        return _scalar(s[p:e]), e

    pos = skip(pos)
    if s[pos] == "[":
        out, p = [], skip(pos + 1)
        if p < n and s[p] == "]":
            return out, p + 1
        while True:
            v, p = item(p, ",]")
            out.append(v)
            p = skip(p)
            if p >= n:
                raise YamlError(no, "unterminated inline list")
            if s[p] == "]":
                return out, p + 1
            if s[p] != ",":
                raise YamlError(no, "expected , or ] in inline list")
            p += 1
    out, p = {}, skip(pos + 1)
    if p < n and s[p] == "}":
        return out, p + 1
    while True:
        p = skip(p)
        e = p
        while e < n and s[e] not in ":,}":
            e += 1
        if e >= n or s[e] != ":":
            raise YamlError(no, "expected key: value in inline map")
        key = _unquote(s[p:e].strip())
        v, p = item(e + 1, ",}")
        out[key] = v
        p = skip(p)
        if p >= n:
            raise YamlError(no, "unterminated inline map")
        if s[p] == "}":
            return out, p + 1
        if s[p] != ",":
            raise YamlError(no, "expected , or } in inline map")
        p += 1


def _value(text: str, no: int):
    t = text.strip()
    if t and t[0] in "[{":
        v, p = _flow(t, 0, no)
        if t[p:].strip():
            raise YamlError(no, "text after inline collection")
        return v
    return _scalar(t)


def _split_key(content: str):
    if content[0] in "[{":
        return None
    quote = None
    for i, ch in enumerate(content):
        if quote:
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch == ":" and (i + 1 == len(content) or content[i + 1] == " "):
            return _unquote(content[:i].strip()), content[i + 1:].strip()
    return None


def _block(lines, i: int, indent: int):
    content, no = lines[i][1], lines[i][2]
    if content == "-" or content.startswith("- "):
        return _list(lines, i, indent)
    if _split_key(content) is None:
        return _value(content, no), i + 1
    return _map(lines, i, indent)


def _list(lines, i, indent):
    out = []
    while i < len(lines) and lines[i][0] == indent and (lines[i][1] == "-" or lines[i][1].startswith("- ")):
        content, no = lines[i][1], lines[i][2]
        rest = content[1:]
        if not rest.strip():
            if i + 1 < len(lines) and lines[i + 1][0] > indent:
                item, i = _block(lines, i + 1, lines[i + 1][0])
            else:
                item, i = None, i + 1
        else:
            col = indent + 1 + (len(rest) - len(rest.lstrip(" ")))
            lines[i] = (col, rest.strip(), no)
            item, i = _block(lines, i, col)
        out.append(item)
    if i < len(lines) and lines[i][0] > indent:
        raise YamlError(lines[i][2], "unexpected indentation")
    return out, i


def _map(lines, i, indent):
    out = {}
    while i < len(lines) and lines[i][0] == indent:
        content, no = lines[i][1], lines[i][2]
        kv = _split_key(content)
        if kv is None:
            raise YamlError(no, "expected 'key: value'")
        key, rest = kv
        if key in out:
            raise YamlError(no, f"duplicate key '{key}'")
        if rest:
            out[key] = _value(rest, no)
            i += 1
        elif i + 1 < len(lines) and lines[i + 1][0] > indent:
            out[key], i = _block(lines, i + 1, lines[i + 1][0])
        elif i + 1 < len(lines) and lines[i + 1][0] == indent and (lines[i + 1][1] == "-" or lines[i + 1][1].startswith("- ")):
            out[key], i = _list(lines, i + 1, indent)
        else:
            out[key] = None
            i += 1
    if i < len(lines) and lines[i][0] > indent:
        raise YamlError(lines[i][2], "unexpected indentation")
    return out, i


def loads(text: str):
    lines = _prepare(text)
    if not lines:
        return None
    val, i = _block(lines, 0, lines[0][0])
    if i != len(lines):
        raise YamlError(lines[i][2], "unexpected indentation")
    return val
