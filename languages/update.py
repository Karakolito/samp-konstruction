"""Pone al dia las traducciones: python languages/update.py

Busca en el codigo los textos de la interfaz (los que van en Tr('...') y los de las constantes marcadas
con {tr}) y, en cada .po de esta carpeta, anade los que falten, sin traducir, y quita los que ya no se
usan. Despues avisa de lo que este mal. Con --check solo avisa, sin escribir nada.

Para otro idioma: copiar pt_BR.po con el codigo nuevo (fr.po), cambiar Language y X-Language-Name en la
cabecera, vaciar o traducir los msgstr y anadirlo en <Resources> de editor_mod.lpi como LANG_xx.
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
STRING = r"(?:'(?:[^'\n]|'')*'|#\$[0-9A-Fa-f]+|#\d+)"
COMMENT = r"\{[^}]*\}|//[^\n]*|\(\*.*?\*\)"
TOKENS = re.compile(rf"(?P<comment>{COMMENT})|(?P<text>{STRING}+)|(?P<word>\w+)|(?P<other>\S)", re.S)
NOT_TEXT = {('area', 'view')}      # la vista no es un panel con titulo (u_tutorial)


def decode(literal):
    """Un literal de Pascal, con sus #$E2, como texto."""
    out = b''
    for part in re.findall(r"'(?:[^']|'')*'|#\$[0-9A-Fa-f]+|#\d+", literal):
        if part[0] == "'":
            out += part[1:-1].encode('latin-1')
        elif part[1] == '$':
            out += bytes([int(part[2:], 16)])
        else:
            out += bytes([int(part[1:])])
    # 'it''s' es una comilla, pero 'a'#10'b' son dos trozos
    return out.replace(b"''", b"'").decode('utf-8')


def texts_of(source):
    """Los textos que se traducen de una unidad, en orden."""
    found = []
    marked = False          # dentro de una constante {tr}
    depth = 0
    field = before = last = ''
    joined = None           # indice del texto al que se le suma el que sigue, si hay un '+'
    for m in TOKENS.finditer(source):
        kind, token = m.lastgroup, m.group()
        if kind == 'comment':
            if token == '{tr}':
                marked, depth, joined, field = True, 0, None, ''
            continue
        if marked:
            if kind == 'text':
                value = decode(token)
                if last == '+' and joined is not None:
                    found[joined] += value
                elif field not in ('id', 'combo') and (field, value) not in NOT_TEXT:
                    found.append(value)
                    joined = len(found) - 1
            elif token == '(':
                depth += 1
            elif token == ')':
                depth -= 1
            elif token == ':':
                field = before
            elif token == ';' and depth == 0:
                marked = False
            if kind == 'word':
                before = token
        elif kind == 'text' and last == '(' and before == 'Tr':
            found.append(decode(token))
        if not marked:
            if kind == 'word':
                before = token
            elif token != '(':
                before = ''
        last = token
    return [t for t in found if re.search(r'[^\W\d_]', t)]


def quoted(text):
    return '"' + text.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n').replace('\t', '\\t') + '"'


def entry(name, text):
    """Los de varias lineas, una debajo de otra."""
    if '\n' not in text.rstrip('\n'):
        return f'{name} {quoted(text)}\n'
    return f'{name} ""\n' + ''.join(quoted(part) + '\n' for part in text.splitlines(True))


def unquoted(line):
    text = line[line.index('"') + 1:line.rindex('"')]
    return re.sub(r'\\(.)', lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), text)


def read_po(path):
    """{texto: traduccion}; la cabecera es la del texto vacio."""
    found, name = {}, None
    both = ['', '']
    for line in open(path, encoding='utf-8'):
        line = line.strip()
        if line.startswith('msgid '):
            if name is not None:
                found[both[0]] = both[1]
            both, name = [unquoted(line), ''], 0
        elif line.startswith('msgstr '):
            name = 1
            both[1] = unquoted(line)
        elif line.startswith('"'):
            both[name] += unquoted(line)
    if name is not None:
        found[both[0]] = both[1]
    return found


def places(text):
    """Como Places en u_lang: lo que Format pone en el texto."""
    return re.findall(r'%[0-9.:*-]*[a-zA-Z%]', re.sub(r'%[a-z_]{3,}%', '', text))


def faults(units, done):
    """Lo que no funcionaria, o quedaria a medias."""
    out = []
    for text in dict.fromkeys(t for texts in units.values() for t in texts):
        new = done.get(text, '')
        if not new:
            out.append(('sin traducir', text))
            continue
        if places(text) != places(new):
            out.append(('otros %d, %s...', text))
        if sorted(re.findall(r'%[a-z_]{3,}%', text)) != sorted(re.findall(r'%[a-z_]{3,}%', new)):
            out.append(('otras teclas', text))
        if (text.count('\n'), text.count('~')) != (new.count('\n'), new.count('~')):
            out.append(('otras lineas o ~', text))
        if (text[:1] == ' ', text[-1:] == ' ') != (new[:1] == ' ', new[-1:] == ' '):
            out.append(('espacios de los extremos', text))
        # los botones que nombra, con el nombre que tienen
        for name in re.findall(r'"([^"%]+)"', text):
            if name in done and f'"{done[name]}"' not in new:
                out.append((f'deberia nombrar "{done[name]}"', text))
    # u_tutorial busca los controles por como empieza su texto
    every = [t for texts in units.values() for t in texts]
    for text in dict.fromkeys(t for t in units['u_tutorialtext.pas'] if t.endswith('*')):
        start = done.get(text, '')
        if not start.endswith('*'):
            out.append(('tiene que acabar en *', text))
            continue
        for other in dict.fromkeys(every):
            if other != text and other != 'Turn off' and re.match(re.escape(text[:-1]) + r'(?![^\W_])', other) and not done.get(other, '').startswith(start[:-1]):
                out.append((f'no empieza como "{start}"', other))
    return out


def main():
    units = {}
    for path in sorted(glob.glob(ROOT + '/u_*.pas')):
        found = texts_of(open(path, encoding='latin-1').read())
        if found:
            units[os.path.basename(path)] = found
    for path in sorted(glob.glob(HERE + '/*.po')):
        done = read_po(path)
        out = entry('msgid', '') + 'msgstr ""\n' + ''.join(quoted(p) + '\n' for p in done.get('', '').splitlines(True))
        seen = set()
        for unit, found in units.items():
            for text in found:
                if text not in seen:
                    seen.add(text)
                    out += f'\n#: {unit}\n' + entry('msgid', text) + entry('msgstr', done.get(text, ''))
        if '--check' not in sys.argv:
            open(path, 'w', encoding='utf-8', newline='\n').write(out)
        wrong = faults(units, done)
        print(f'{os.path.basename(path)}: {len(seen)} textos, {len(wrong)} avisos')
        for what, text in wrong[:int(os.environ.get('MAX', 40))]:
            print(f'  {what}: {text[:110]!r}')


if __name__ == '__main__':
    main()
