#!/usr/bin/env python3
"""Chooses moves / target / third-star goal per stage from the traces of tools/trace_balance.gd so that the bot's win rate falls into a band.
Usage: tune_balance.py trace files...           shows what would change
       tune_balance.py --apply trace files...   writes data/levels/level_NNN.json (stages 1-100)
       tune_balance.py --table trace files...   prints the TUNED table of src/levels/endless_levels.gd (stages 101 and up)
The bands are estimates: a bot is not a player."""
import json
import pathlib
import re
import sys

LEVELS = pathlib.Path(__file__).resolve().parent.parent / "data" / "levels"
SLACK = 0.03   # closer to the band than this: left alone (48 games per stage are noisy)

# band of the bot's win rate per stage [estimate]: easy start, slow climb, bosses (every 10th) a step harder, a hard but fair last stage
def band(s):
    if s<=10: lo,hi=.85,1.0
    elif s<=20: lo,hi=.78,.97
    elif s<=30: lo,hi=.70,.92
    elif s<=40: lo,hi=.62,.86
    elif s<=60: lo,hi=.56,.82
    elif s<=99: lo,hi=.52,.78
    elif s==100: lo,hi=.45,.60
    else: lo,hi=.45,.78
    if s%10==0 and s<100: lo-=.10; hi-=.08
    return lo,hi
def load(files):
    r={}
    for f in files:
        for l in open(f):
            m=re.match(r'ST (\d+) moves (\d+) target (\d+) type (\d+) stars (\d+) time (\d+)',l)
            if m:   # a later file with 0 seeds only renews what the stage asks for now
                cur=int(m[1]); r.setdefault(cur,{'g':[]}).update(moves=int(m[2]),target=int(m[3]),type=int(m[4]),stars=int(m[5]),time=int(m[6]))
            elif l.startswith('T '): r[cur]['g'].append([int(x) for x in l.split()[1:]])
    return r
def need(g,t):
    for i,x in enumerate(g):
        if x>=t: return i+1
    return 99
def win(e,m,t): return sum(need(g,t)<=m for g in e['g'])/len(e['g'])
def stars(e,m,t):
    left=sorted(m-need(g,t) for g in e['g'] if need(g,t)<=m)
    if len(left)<5: return max(1,-(-m//4))
    return min(m-1,max(1,left[int((len(left)-1)*.85)]))
def fix(s,e):
    lo_m,hi_m=8,(30 if s<=100 else 36)
    lo,hi=band(s); m,t=e['moves'],e['target']; w=win(e,m,t)
    if lo-SLACK<=w<=hi+SLACK: return m,t,w,w
    mid=(lo+hi)/2; best=None
    for dm in range(-6,7):
        for k in range(-30,31):
            nm=m+dm; nt=round(t*(1+k/100)); 
            if e['type']==1: nt=round(nt/5)*5 if nt%5 and k else nt
            if not lo_m<=nm<=hi_m or (k and nt==t): continue
            nw=win(e,nm,nt)
            tl,th=(lo+.04,hi-.04)
            miss=max(0,tl-nw,nw-th)
            c=miss*100+abs(dm)*1.0+abs(k)*.35+(1 if dm and k else 0)
            if best is None or c<best[0]: best=(c,nm,nt,nw)
    return best[1],best[2],w,best[3]
def main():
    args=sys.argv[1:]; mode=''
    if args and args[0].startswith('--'): mode=args.pop(0)
    r=load(args); table=[]
    for s in sorted(r):
        e=r[s]; m,t,w,nw=fix(s,e)
        if (m,t)==(e['moves'],e['target']): continue
        st=stars(e,m,t)
        if s>100: table.append('%d: [%d, %d, %d]'%(s,m,t,st))
        if mode!='--table':
            print('%d: win %.2f -> %.2f  moves %d>%d target %d>%d stars %d>%d%s'%(s,w,nw,e['moves'],m,e['target'],t,e['stars'],st,' timed' if e['time'] else ''))
        if mode=='--apply' and s<=100:
            f=LEVELS/('level_%03d.json'%s); d=json.loads(f.read_text())
            d['moves']=m; d['objective']['count']=t; d['star_moves']=st; d['meta'].update(bot_win_rate=round(nw,2),bot_seeds=len(e['g']))
            f.write_text(json.dumps(d,indent='\t')+'\n')
    if mode=='--table': print('{'+', '.join(table)+'}')
    else: print('%d stages looked at'%len(r))


if __name__=='__main__':
    main()
