import re, sys, pathlib
# Pretty-print the <body> of a design HTML page as indented text so the
# structure (and only the structure) is readable in a terminal.
src = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8')
body = src.split('<body>',1)[1].rsplit('</body>',1)[0]
body = re.sub(r'<svg.*?</svg>', '[svg]', body, flags=re.S)
body = re.sub(r'</(div|span|body|h1|h2|p|b|small|i|a|u|li)>', r'</\1>\n', body)
body = re.sub(r'<(?!/)', '\n<', body)
out=[]
for line in body.split('\n'):
    line=line.strip()
    if not line: continue
    depth=0
    for tok in re.findall(r'</?\w+|[^<]+', line):
        if tok.startswith('</'): depth-=1
        elif tok.startswith('<'): depth+=1
    out.append('  '*max(depth,0)+line)
sys.stdout.reconfigure(encoding='utf-8')
print('\n'.join(out))
