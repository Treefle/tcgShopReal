"""Card balance check for resources/cards/*.tres (DESIGN.md §39).

Run from the tcg folder:  python3 tools/check_card_balance.py
Prints every card whose stats or text are off the budget, or whose text
uses a keyword, trigger or effect that DESIGN.md §20-21 doesn't allow.
"""
import glob, math, os, re

KW={'Taunt':1,'Haste':2,'Ward':1,'Lifelink':1,'Fortify':2}
TRIG={'On play':1.0,'On attack':1.5,'At end of turn':2.0,"Whenever an opponent's character enters":1.5,'Whenever an opponent plays a spell':1.5,'When this dies':1.0}
EFF=[
 (r"^Deal (\d+) damage to opponent's hero\.$", lambda m:int(m[1])),
 (r"^Deal (\d+) damage to (?:target|that) character\.$", lambda m:math.ceil(1.5*int(m[1]))),
 (r"^Draw a card\.$", lambda m:3),
 (r"^Draw a card if you control a character\.$", lambda m:2),
 (r"^Draw a card if you have less than 3 cards\.$", lambda m:2),
 (r"^Gain (\d+) life\.$", lambda m:math.ceil(int(m[1])/2)),
 (r"^Give a character \+(\d+)/\+(\d+) until end of turn\.$", lambda m:max(1,(int(m[1])+int(m[2]))//2)),
 (r"^Give a character \+(\d+)/\+(\d+) permanently\.$", lambda m:int(m[1])+int(m[2])),
 (r"^Give a character \+(\d+) DEF until end of turn\.$", lambda m:math.ceil(int(m[1])/2)),
 (r"^Create a 1/1 token\.$", lambda m:2),
 (r"^Return a card from your discard pile to your hand\.$", lambda m:2),
 (r"^Reduce the cost of your next spell by 1\.$", lambda m:1),
 (r"^Give a character Ward\.$", lambda m:1),
 (r"^Give your other characters Ward\.$", lambda m:3),
 (r"^Paralyze target character\.$", lambda m:2),
 (r"^Put a counter on this card\.$", lambda m:2),
]
RB={0:0,1:0,2:1,3:1,4:2}
def text_cost(text, is_char, errs, is_item=False):
    total=0; kws=[]
    # split keywords prefix
    sents=[s.strip()+'.' for s in text.split('.') if s.strip()]
    i=0
    while i<len(sents) and sents[i][:-1] in KW:
        if not is_char: errs.append('keyword on non-character')
        kws.append(sents[i][:-1]); total+=KW[sents[i][:-1]]; i+=1
    rest=' '.join(sents[i:])
    if not rest: return total,kws,False
    m=re.match(r"^(On play|On attack|At end of turn|Whenever an opponent's character enters|Whenever an opponent plays a spell|When this dies): (.*)$",rest)
    if not m:
        if is_char and not kws: return total,kws,True  # flavor static line
        errs.append('unparsed: '+rest); return total,kws,False
    trig=m[1]
    if not is_char and trig!='On play': errs.append('persistent trigger on non-character')
    effs=[s.strip()+'.' for s in m[2].split('.') if s.strip()]
    # rejoin "1/1" fine, no dots
    sub=0
    for e in effs:
        for pat,f in EFF:
            mm=re.match(pat,e)
            if mm: sub+=f(mm); break
        else: errs.append('bad effect: '+e)
        if 'that character' in e and trig!="Whenever an opponent's character enters": errs.append('that character outside entry trigger')
        if 'Put a counter' in e and not is_char: errs.append('counter on non-character')
        if 'permanently' in e and not is_item: errs.append('equipment effect on a non-item')
    total+=round(sub*TRIG[trig]+1e-9)
    return total,kws,False

def read_card(path):
    res = open(path, encoding="utf-8").read().split("[resource]", 1)[1]
    d = {}
    for m in re.finditer(r"^(\w+) = (.*)$", res, re.M):
        d[m.group(1)] = m.group(2)
    return d

def main():
    here = os.path.dirname(os.path.abspath(__file__))
    cards = sorted(glob.glob(os.path.join(here, "..", "resources", "cards", "*.tres")))
    problems = 0
    for path in cards:
        d = read_card(path)
        name = os.path.basename(path)
        t = int(d.get("card_type", 0)); rar = int(d.get("rarity", 0))
        cost = int(d.get("energy_cost", 0))
        text = d.get("description", "").strip('"')
        errs = []
        tc, kws, _ = text_cost(text, t == 0, errs, t == 2)
        if t == 0:
            a, h, df = int(d.get("attack", 0)), int(d.get("hp", 0)), int(d.get("defense", 0))
            budget = 2 * cost + 2 + RB[rar] - tc
            value = a + h + 2 * df
            if value != budget:
                errs.append("stats %d/%d/%d = %d, budget %d" % (a, h, df, value, budget))
        else:
            budget = 2 * cost + 1 + RB[rar]
            if abs(tc - budget) > 1:
                errs.append("text worth %d, budget %d" % (tc, budget))
        for e in errs:
            problems += 1
            print("%s: %s" % (name, e))
    print("%d cards checked, %d notes" % (len(cards), problems))

if __name__ == "__main__":
    main()
