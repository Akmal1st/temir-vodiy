"""Kadrlardan tayyor rolik: python3 tools/blender/montaj.py kadrlar_papkasi chiqish.mp4 [eni=1920]"""
import subprocess, sys, os, tempfile
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..')); D, OUT = sys.argv[1], sys.argv[2]; W = int(sys.argv[3]) if len(sys.argv) > 3 else 1920
FPS, H, P = 24, W * 9 // 16 // 2 * 2, round(W / 2.39 / 2) * 2
SHOTS = [('vodiy', 156), ('baza', 144), ('legion', 156), ('shimol', 144), ('jang', 144), ('relsli', 96), ('orbital', 120), ('nom', 228)]
AT, n = {}, 0
for s, k in SHOTS: AT[s] = n / FPS; n += k
END = n / FPS
SAY = [('vodiy', 1.2, 5.9, 'Oqtoş vodiysi. Yer ostida ruda, yer ustida uyimiz.'), ('baza', 0.7, 5.4, 'Ruda bizga iş va yoruğlik berdi.'), ('legion', 0.7, 5.9, 'Keyin uni tortib olişga Legion keldi.'),
       ('shimol', 0.7, 5.4, 'Şimoliy Ittifoq safga turdi.'), ('jang', 0.3, 3.0, 'Ruda uçun uruş boşlanadi.'), ('nom', 0.5, 2.6, 'Uy uçun ğalaba qilinadi.')]
# (sahna, soniya, ovoz, balandlik)
FX = [('baza', 4.2, 'go_harvester', 0.35), ('legion', 5.9, 'shot_htank', 0.25), ('shimol', 0.1, 'march', 0.5), ('shimol', 3.0, 'march', 0.4),
      ('jang', 0.45, 'shot_ltank', 0.8), ('jang', 0.8, 'shot_htank', 0.45), ('jang', 1.05, 'shot_htank', 0.9), ('jang', 1.25, 'bigboom', 0.9), ('jang', 1.7, 'shot_htank_2', 0.5), ('jang', 1.85, 'boom_2', 0.5), ('jang', 2.2, 'shot_laser', 0.6),
      ('jang', 2.5, 'shot_htank', 0.4), ('jang', 3.0, 'shot_ltank_2', 0.5), ('jang', 3.15, 'boom_3', 0.55), ('jang', 3.55, 'shot_htank_2', 0.9), ('jang', 3.7, 'bigboom_2', 0.95),
      ('relsli', 1.72, 'shot_railgun', 1.0), ('relsli', 1.85, 'boom', 0.8), ('relsli', 2.0, 'boom_2', 0.7), ('relsli', 2.15, 'boom_3', 0.6), ('relsli', 1.9, 'bigboom', 0.7),
      ('orbital', 0.2, 'orbital', 0.7), ('orbital', 1.55, 'bigboom', 1.2), ('orbital', 1.7, 'bigboom_2', 1.0), ('orbital', 2.1, 'boom', 0.6), ('orbital', 2.6, 'boom_3', 0.5),
      ('nom', 3.12, 'bigboom', 0.8)] + [('jang', 0.25 + 0.4 * i, 'shot_rifle' + ('_2' if i % 2 else ''), 0.28) for i in range(13)]
hit, title = AT['orbital'] + 1.5, AT['nom'] + 3.12
S = os.path.join(ROOT, 'godot/data/sounds'); tmp = tempfile.mkdtemp(); FONT = os.path.join(ROOT, 'godot/data/fonts/jersey15.ttf')
lst = os.path.join(tmp, 'k.txt')
with open(lst, 'w') as f:
    for s, k in SHOTS:
        for i in range(k):
            p = os.path.abspath(f'{D}/{s}_{i:04d}.jpg'); assert os.path.exists(p), p
            f.write(f"file '{p}'\nduration {1 / FPS:.6f}\n")
v = [f'[0:v]settb=AVTB,setpts=N/{FPS}/TB,fps={FPS},scale={W}:{P}:flags=lanczos,format=gbrp,split[a][b]',
     f"[b]scale={W // 4}:-2,curves=all='0/0 0.62/0 0.85/0.35 1/0.9',gblur=sigma={W / 240:.1f},split[b1][b2]", f'[b2]gblur=sigma={W / 60:.1f}[b3]', '[b1][b3]blend=all_mode=average,scale=%d:%d:flags=bicubic[g]' % (W, P),
     f'[a][g]blend=all_mode=screen:all_opacity=0.75,vignette=PI/5.2,noise=alls=2:allf=t,format=yuv420p,pad={W}:{H}:0:{(H - P) // 2}:black']
c = AT['nom']; v[-1] += f",fade=t=in:st=0:d=1.6,fade=t=out:st={END - 1.3:.2f}:d=1.2,fade=t=out:st={c - 0.45:.3f}:d=0.42:enable='lt(t,{c - 0.001:.3f})',fade=t=in:st={c:.3f}:d=0.8:enable='gte(t,{c - 0.001:.3f})'"
for i, (s, a, b, t) in enumerate(SAY):
    a, b = a + AT[s], b + AT[s]; tf = os.path.join(tmp, f't{i}.txt'); open(tf, 'w').write(t)
    v[-1] += f",drawtext=fontfile={FONT}:textfile={tf}:fontsize={round(38 * W / 1280)}:fontcolor=0xf3e6cf:x=(w-tw)/2:y={(H + P) // 2 + (H - P) // 4 - round(20 * W / 1280)}:alpha='clip(min((t-{a:.2f})/0.5,({b:.2f}-t)/0.5),0,1)':enable='between(t,{a:.2f},{b:.2f})'"
v[-1] += '[v]'
inp, au = ['-f', 'concat', '-safe', '0', '-i', lst], []
def add(path, flt, args=()): inp.extend([*args, '-i', path]); k = len(au) + 1; au.append(f'[{k}:a]aresample=48000,aformat=channel_layouts=stereo,{flt}[s{k}]')
cut = f'afade=t=out:st={hit - 0.25:.2f}:d=0.25,atrim=0:{hit:.2f}'
add(f'{S}/music_a_calm.ogg', f'volume=0.42,afade=t=in:st=0:d=2.5,{cut}')
add(f'{S}/music_a_fight.ogg', f"volume=0.45,afade=t=in:st={AT['legion']:.2f}:d=0.6,{cut}")
add(f'{S}/music_a_peak.ogg', f"volume=0.4,afade=t=in:st={AT['jang'] - 0.3:.2f}:d=0.3,{cut}")
L = END - title; add(f'{S}/music_menu.ogg', f'volume=0.75,atrim=0:{L:.2f},afade=t=out:st={L - 2.2:.2f}:d=2.1,adelay={int(title * 1000)}:all=1')
add(f'anoisesrc=c=brown:r=48000:d={END}:a=0.5', f"lowpass=f=520,highpass=f=90,tremolo=f=0.13:d=0.6,volume='if(lt(t,8),0.30,if(gt(t,{hit + 1:.2f}),0.38,0.05))':eval=frame,afade=t=in:d=1.5,afade=t=out:st={END - 2:.2f}:d=2", ('-f', 'lavfi'))
for a, b, k in (('baza', 'baza', 0.10), ('legion', 'legion', 0.30), ('shimol', 'jang', 0.16)):   # motorlar gumburlashi
    d = AT[b] - AT[a] + dict(SHOTS)[b] / FPS; add(f'anoisesrc=c=brown:r=48000:d={d:.2f}:a=0.9', f'lowpass=f=130,tremolo=f=17:d=0.55,volume={k * 2.2:.2f},afade=t=in:d=0.8,afade=t=out:st={d - 0.5:.2f}:d=0.5,adelay={int(AT[a] * 1000)}:all=1', ('-f', 'lavfi'))
for s, t, w, k in FX: add(f'{S}/{w}.wav', f'volume={k * 1.35:.2f},adelay={int((AT[s] + t) * 1000)}:all=1')
mix = ''.join(f'[s{i + 1}]' for i in range(len(au))) + f'amix=inputs={len(au)}:normalize=0:duration=longest,atrim=0:{END:.3f},volume=2.0,alimiter=limit=0.84:attack=4:release=120:level=0[m]'
sc = os.path.join(tmp, 'f.txt'); open(sc, 'w').write(';\n'.join(v + au + [mix]))
subprocess.run(['ffmpeg', '-y', '-v', 'error', *inp, '-/filter_complex', sc, '-map', '[v]', '-map', '[m]', '-t', f'{END:.3f}', '-c:v', 'libx264', '-preset', 'medium', '-crf', '21', '-pix_fmt', 'yuv420p', '-r', str(FPS), '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', OUT], check=True)
print('tayyor', OUT, round(END, 2), 's')
