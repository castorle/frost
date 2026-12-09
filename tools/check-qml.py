#!/usr/bin/env python3
"""Contrôle de structure des fichiers QML, sans Quickshell ni ses types.

qmllint ne sait pas analyser un objet dont il ne connaît pas le type (tous ceux de
Quickshell et du shell) : il laisse passer des erreurs qui empêchent pourtant le shell
de démarrer. Ce script repère, objet par objet :
- un `id`, une propriété ou un gestionnaire (`onX`) posés deux fois
  (« Property value set multiple times ») ;
- une propriété ou un signal déclarés deux fois ;
- une méthode JavaScript récente que le moteur de Qt ne connaît pas (flatMap…) : elle
  passe qmllint, puis lève une TypeError à l'exécution.

Usage : python3 -I tools/check-qml.py [fichiers…] (tous les .qml suivis par git sinon).
Code de sortie 1 en cas d'erreur.
"""
import re
import subprocess
import sys

IDENT = re.compile(r"[A-Za-z_][\w]*(?:\.[A-Za-z_][\w]*)*")
CONT = set("?:.+-*/&|=<>,)]%")
REGEX_BEFORE = set("(,=:[!&|?{};+-*%<>~^")

# Absentes du moteur JavaScript de Qt (V4, vérifié avec Qt 6.12) : TypeError à l'appel.
# Remplacements : boucle ou reduce, replace(/…/g), regex.exec en boucle, arr[arr.length - 1],
# slice().sort(), trim(), Object.entries / Object.keys.
UNSUPPORTED = re.compile(
    r"\.(flatMap|flat|at|findLast|findLastIndex|toSorted|toReversed|toSpliced|with|replaceAll|matchAll|trimStart|trimEnd)\s*\("
    r"|\b(Object\.(?:fromEntries|hasOwn|groupBy)|Promise\.allSettled|structuredClone|globalThis)\b")


def strip(src: str) -> str:
    """Commentaires retirés, contenu des chaînes et des expressions régulières remplacé
    par des espaces (retours à la ligne gardés) : les accolades qui restent sont celles
    du code."""
    out = []
    i, n = 0, len(src)
    last = ""  # dernier caractère significatif

    def blank(text: str) -> str:
        return "".join("\n" if c == "\n" else " " for c in text)

    def template(i: int) -> int:
        """Gabarit `…${expr}…` à partir de i (après le `) : rend la position après la fin."""
        while i < n:
            c = src[i]
            if c == "\\":
                out.append(blank(src[i:i + 2]))
                i += 2
            elif c == "`":
                out.append("`")
                return i + 1
            elif src.startswith("${", i):
                out.append("${")
                i = code(i + 2, "}")
                out.append("}")
            else:
                out.append("\n" if c == "\n" else " ")
                i += 1
        return i

    def code(i: int, stop: str | None) -> int:
        nonlocal last
        depth = 0
        while i < n:
            c = src[i]
            if stop and c == stop and depth == 0:
                return i + 1
            if src.startswith("//", i):
                j = src.find("\n", i)
                i = n if j < 0 else j
                continue
            if src.startswith("/*", i):
                j = src.find("*/", i + 2)
                j = n if j < 0 else j + 2
                out.append(blank(src[i:j]))
                i = j
                continue
            if c in "\"'":
                j = i + 1
                while j < n and src[j] != c and src[j] != "\n":
                    j += 2 if src[j] == "\\" else 1
                out.append(c + blank(src[i + 1:j]) + c)
                i = j + 1
                last = c
                continue
            if c == "`":
                out.append("`")
                i = template(i + 1)
                last = "`"
                continue
            if c == "/" and (last == "" or last in REGEX_BEFORE or re.search(r"\breturn\s*$", "".join(out[-3:]))):
                j, cls = i + 1, False
                while j < n and src[j] != "\n":
                    if src[j] == "\\":
                        j += 2
                        continue
                    if src[j] == "[":
                        cls = True
                    elif src[j] == "]":
                        cls = False
                    elif src[j] == "/" and not cls:
                        break
                    j += 1
                j += 1
                while j < n and src[j].isalpha():
                    j += 1
                out.append(blank(src[i:j]).replace(" ", "x", 1))
                i = j
                last = "x"
                continue
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
            out.append(c)
            if not c.isspace():
                last = c
            i += 1
        return i

    code(0, None)
    return "".join(out)


class Checker:
    def __init__(self, path: str, text: str):
        self.path, self.s, self.i, self.errors = path, text, 0, []

    def line(self, pos: int) -> int:
        return self.s.count("\n", 0, pos) + 1

    def ws(self, newlines: bool = True) -> None:
        while self.i < len(self.s) and (self.s[self.i] in " \t;" or (newlines and self.s[self.i] in "\r\n")):
            self.i += 1

    def balanced(self) -> None:
        """Saute un bloc équilibré qui commence à self.i ({, [ ou ()."""
        pairs = {"{": "}", "[": "]", "(": ")"}
        stack = []
        while self.i < len(self.s):
            c = self.s[self.i]
            if c == "`":
                self.template()
                continue
            if c in pairs:
                stack.append(pairs[c])
            elif stack and c == stack[-1]:
                stack.pop()
                if not stack:
                    self.i += 1
                    return
            self.i += 1

    def template(self) -> None:
        """Gabarit `…${…}…` à partir de self.i (sur le `), sur plusieurs lignes au besoin."""
        self.i += 1
        while self.i < len(self.s):
            c = self.s[self.i]
            if c == "`":
                self.i += 1
                return
            if self.s.startswith("${", self.i):
                self.i += 1
                self.balanced_code()
                continue
            self.i += 1

    def balanced_code(self) -> None:
        """Bloc {…} de code à partir de self.i, gabarits imbriqués compris."""
        depth = 0
        while self.i < len(self.s):
            c = self.s[self.i]
            if c == "`":
                self.template()
                continue
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    self.i += 1
                    return
            self.i += 1

    def expression(self) -> None:
        """Valeur JavaScript d'une propriété : jusqu'à la fin de l'instruction."""
        depth = 0
        while self.i < len(self.s):
            c = self.s[self.i]
            if c == "`":
                self.template()
                continue
            if c in "([{":
                depth += 1
            elif c in ")]}":
                if depth == 0:
                    return
                depth -= 1
            elif c == "\n" and depth == 0:
                before = self.s[:self.i].rstrip()
                after = self.s[self.i:].lstrip()
                if not (before and before[-1] in CONT) and not (after and after[0] in CONT and after[0] != ")"):
                    return
            elif c == ";" and depth == 0:
                return
            self.i += 1

    def obj(self, name: str, start: int) -> None:
        """Corps d'un objet, à partir de self.i (après son {)."""
        seen: dict[str, int] = {}

        def record(key: str, pos: int, what: str) -> None:
            if key in seen:
                self.errors.append(f"{self.path}:{self.line(pos)}: {what} « {key} » déjà posé ligne {seen[key]} (objet {name}, ligne {self.line(start)})")
            else:
                seen[key] = self.line(pos)

        while True:
            self.ws()
            if self.i >= len(self.s) or self.s[self.i] == "}":
                self.i += 1
                return
            pos = self.i
            m = re.compile(r"(?:(?:readonly|required|default)\s+)*property\s+[\w.<>]+\s+(\w+)").match(self.s, self.i)
            if m:
                self.i = m.end()
                record(m.group(1), pos, "propriété")
                self.ws(False)
                if self.i < len(self.s) and self.s[self.i] == ":":
                    self.i += 1
                    self.value(m.group(1))
                continue
            m = re.compile(r"signal\s+(\w+)").match(self.s, self.i)
            if m:
                self.i = m.end()
                record(m.group(1), pos, "signal")
                self.ws(False)
                if self.i < len(self.s) and self.s[self.i] == "(":
                    self.balanced()
                continue
            m = re.compile(r"(?:async\s+)?function\s+(\w+)\s*\(").match(self.s, self.i)
            if m:
                self.i = m.end() - 1
                record(m.group(1), pos, "fonction")
                self.balanced()
                self.ws(False)
                if self.s[self.i:self.i + 1] == ":":
                    self.i += 1
                    self.ws(False)
                    t = IDENT.match(self.s, self.i)
                    self.i = t.end() if t else self.i
                self.ws()
                if self.s[self.i:self.i + 1] == "{":
                    self.balanced()
                continue
            m = re.compile(r"component\s+(\w+)\s*:\s*([\w.]+)\s*\{").match(self.s, self.i)
            if m:
                self.i = m.end()
                self.obj(m.group(2), pos)
                continue
            m = re.compile(r"([\w.]+)\s+on\s+([\w.]+)\s*\{").match(self.s, self.i)
            if m:
                self.i = m.end()
                self.obj(f"{m.group(1)} on {m.group(2)}", pos)
                continue
            m = re.compile(r"enum\s+\w+\s*\{").match(self.s, self.i)
            if m:
                self.i = m.end() - 1
                self.balanced()
                continue
            m = IDENT.match(self.s, self.i)
            if not m:
                self.errors.append(f"{self.path}:{self.line(pos)}: structure non reconnue « {self.s[pos:pos + 30].strip()} »")
                self.balanced() if self.s[self.i] in "{[(" else None
                self.i += 1
                continue
            key = m.group(0)
            self.i = m.end()
            self.ws(False)
            c = self.s[self.i:self.i + 1]
            if c == "{":
                self.i += 1
                if key[:1].isupper() or "." in key and key.split(".")[-1][:1].isupper():
                    self.obj(key, pos)
                else:
                    self.obj(f"{name}.{key}", pos)  # groupe : anchors { … }
            elif c == ":":
                self.i += 1
                record(key, pos, "id" if key == "id" else "valeur")
                self.value(key)
            elif key in ("pragma", "import"):
                self.expression()
            else:
                self.errors.append(f"{self.path}:{self.line(pos)}: « {key} » sans « : » ni « {{ »")
                self.expression()

    def value(self, key: str) -> None:
        self.ws(False)
        m = re.compile(r"([\w.]+)\s*\{").match(self.s, self.i)
        if m and m.group(1).split(".")[-1][:1].isupper():
            pos = self.i
            self.i = m.end()
            self.obj(m.group(1), pos)
        else:
            self.expression()

    def run(self) -> list[str]:
        while True:
            self.ws()
            if self.i >= len(self.s):
                return self.errors
            m = re.compile(r"(pragma|import)\b[^\n]*").match(self.s, self.i)
            if m:
                self.i = m.end()
                continue
            m = re.compile(r"([\w.]+)\s*\{").match(self.s, self.i)
            if not m:
                self.errors.append(f"{self.path}:{self.line(self.i)}: objet racine introuvable")
                return self.errors
            pos = self.i
            self.i = m.end()
            self.obj(m.group(1), pos)


def unsupported(path: str, text: str) -> list[str]:
    """Méthodes JavaScript absentes du moteur de Qt (texte déjà sans commentaires ni chaînes)."""
    return [f"{path}:{text.count(chr(10), 0, m.start()) + 1}: « {m.group(1) or m.group(2)} » n'existe pas dans le moteur JavaScript de Qt (TypeError à l'exécution)"
            for m in UNSUPPORTED.finditer(text)]


def main() -> int:
    files = sys.argv[1:] or subprocess.run(["git", "ls-files", "*.qml"], capture_output=True, text=True, check=True).stdout.split()
    errors = []
    for f in files:
        text = strip(open(f, encoding="utf-8").read())
        errors += Checker(f, text).run() + unsupported(f, text)
    for e in errors:
        print(e)
    print(f"{len(files)} fichiers QML vérifiés, {len(errors)} erreur(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
