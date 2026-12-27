"""Koloniyalar turniri natijalari (tests/output/turnir=*.log, turnir=N — raqib.gd).
Ustunlik — 15-daqiqadagi (yoki tugagan paytdagi) mulk nisbati, log2; juftlikda tomonlar almashgan ikki o'yin o'rtachasi olinadi.
Koloniya o'z fraksiyasi ichida solishtiriladi: hammasi bir xil raqiblar bilan o'ynaydi. Farqi ikki xatodan (±) katta bo'lsa — ishonchli."""
import glob, re, statistics as st
rows = []
for f in glob.glob('godot/tests/output/turnir=*.log'):
    g = re.findall(r'^turnir (\d+) (\w+) (\w+) tomon (\d) natija (\S+) vaqt (\d+) ustunlik (\S+) yordam (\d+) (\d+)', open(f).read(), re.M)
    if len(g) == 2: rows.append(g)
if not rows: raise SystemExit("natija yo'q")
lead = {}; wins = {}; aid = {}
for g in rows:
    a, b = g[0][1:3]
    v = sum(float(x[6]) for x in g) / 2
    lead.setdefault(a, []).append((b, v)); lead.setdefault(b, []).append((a, -v))
    for x in g:
        for c, own, k in ((a, '1', x[7]), (b, '0', x[8])):
            w = wins.setdefault(c, [0, 0, 0]); w[1 if x[4] == '-' else 0 if x[4] == own else 2] += 1
            aid.setdefault(c, []).append(int(k))
north = {g[0][1] for g in rows}
print(f"{len(rows)} juftlik, {2 * len(rows)} o'yin")
for name, side in (('Shimol', north), ('Legion', set(lead) - north)):
    base = st.mean(v for c in side for _, v in lead[c])
    print(f'\n{name}: fraksiya ustunligi {base:+.2f}')
    for c in sorted(side, key=lambda c: -st.mean(v for _, v in lead[c])):
        v = [x for _, x in lead[c]]
        d = st.mean(v) - base
        e = st.stdev(v) / len(v) ** .5 if len(v) > 1 else 9
        w = wins[c]
        print(f"  {c:9} {d:+.2f} ± {e:.2f}{' !' if abs(d) > 2 * e else '  '}  g'alaba {w[0]}, tugamagan {w[1]}, mag'lub {w[2]}; yordam o'rtacha {st.mean(aid[c]):.1f}")
print('\nJuftliklar (qator ustunligi):\n' + ' ' * 9 + ''.join(f'{b:>10}' for b in sorted(set(lead) - north)))
for a in sorted(north):
    print(f'{a:9}' + ''.join(f"{st.mean([v for o, v in lead[a] if o == b] or [0]):+10.2f}" for b in sorted(set(lead) - north)))
