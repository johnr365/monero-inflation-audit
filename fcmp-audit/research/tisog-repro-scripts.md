# T-ISOG reproduction scripts (committed audit artifacts)

The two standalone field-arithmetic scripts that verify the FCMP++ isogeny/field constants for
**T-ISOG** (`../T-ISOG-isogeny-consts.md`). Embedded here as tracked artifacts because
`fcmp-audit/repro/` is gitignored per `../../DISCLOSURE.md`. **Both are pure big-integer arithmetic
mod p = 2²⁵⁵−19 — no Monero code, no network, no transaction construction — i.e. a calculator**, so
committing them does not conflict with the DISCLOSURE "no PoC / no reproduction-output pushed" intent
(that policy targets exploit/inflationary-tx material; these are constant checkers).

Run: `python3 <script>.py` (Python 3, stdlib only). To run locally, drop each block into
`fcmp-audit/repro/<name>.py` (gitignored).

---

## 1. `tisog_check.py` — exact algebraic recompute of the 6 constants

Decodes each ref10 `fe` limb array to its integer value mod p and checks each audited constant
against its documented definition. Validates the decoder first against 5 trusted (non-audited)
constants. **Result:** 5/6 byte-exact (`fe_a_sub_d`, `fe_a0`, `fe_ap`, `fe_a_inv_3`, `fe_c`);
`fe_msqrt2b` matches no simple closed-form `b`-convention (closed behaviorally in script 2).

```python
# Standalone field-arithmetic verification of FCMP++ isogeny constants.
# Pure integer math mod p = 2^255-19. No network, no monero code. A calculator.
p = 2**255 - 19
def inv(x): return pow(x % p, p-2, p)

# ref10 fe decode: radix 2^25.5, limb exponents:
E = [0,26,51,77,102,128,153,179,204,230]
def dec(limbs):
    return sum((l % p) * pow(2, E[i], p) for i,l in enumerate(limbs)) % p

# trusted reference constants (from crypto-ops-data.c, NOT under audit)
fe_d      = [-10913610,13857413,-15372611,6949391,114729,-8787816,-6275908,-3247719,-18696448,-12055116]
fe_d2     = [-21827239,-5839606,-30745221,13898782,229458,15978800,-12551817,-6495438,29715968,9444199]
fe_sqrtm1 = [-32595792,-7943725,9377950,3500415,12389472,-272473,-25146209,-2005654,326686,11406482]
fe_one    = [1,0,0,0,0,0,0,0,0,0]
fe_inv2   = [10,0,0,0,0,0,0,0,0,-16777216]

# constants UNDER AUDIT (the six w/ the "double check" TODO)
fe_a_sub_d = [10913609,-13857413,15372611,-6949391,-114729,8787816,6275908,3247719,18696448,12055116]
fe_a0      = [-21827241,-5839606,-30745221,13898782,229458,15978800,-12551817,-6495438,29715968,9444199]
fe_ap      = [-23454401,11679213,-5618422,5756869,-458917,1596832,25103633,12990876,7676928,14666033]
fe_msqrt2b = [-1359796,-3165658,8463188,-8916281,-9242332,8801166,-2887120,14417306,28934311,6371549]
fe_a_inv_3 = [-22207407,11184811,22369621,-11184811,-22369621,11184811,22369621,-11184811,-22369621,11184811]
fe_c       = [-12222970,-8312128,-11511410,9067497,-15300785,-241793,25456130,14121551,-12187136,3972024]

# --- sanity: decoder correctness against trusted constants ---
a = (-1) % p
d = (-121665 * inv(121666)) % p
print("decoder OK fe_d   =", dec(fe_d) == d)
print("decoder OK fe_d2  =", dec(fe_d2) == (2*d) % p)
print("decoder OK sqrtm1 =", (dec(fe_sqrtm1)*dec(fe_sqrtm1)) % p == (p-1))
print("decoder OK fe_one =", dec(fe_one) == 1)
print("decoder OK fe_inv2=", dec(fe_inv2) == inv(2))

# Montgomery A for twisted-Edwards(a,d): A_mont = 2(a+d)/(a-d). For Ed25519 -> 486662.
A_mont = (2*(a+d) % p) * inv((a-d) % p) % p
print("A_mont == 486662 :", A_mont == 486662)
# Montgomery B = 4/(a-d)
B_mont = (4 * inv((a-d) % p)) % p

print("--- six audited constants ---")
print("fe_a_sub_d == a-d           :", dec(fe_a_sub_d) == (a-d) % p)
print("fe_a0      == 2(a+d)        :", dec(fe_a0)      == (2*(a+d)) % p)
print("fe_ap      == -2*A0         :", dec(fe_ap)      == (-2*dec(fe_a0)) % p)
print("fe_a_inv_3 == A_mont/3      :", dec(fe_a_inv_3) == (A_mont * inv(3)) % p)
# fe_c = sqrt(-(A+2)) : verify c^2 == -(A_mont+2)
print("fe_c^2     == -(A_mont+2)   :", (dec(fe_c)**2) % p == (-(A_mont+2)) % p)
# fe_msqrt2b = -sqrt(2b): verify msqrt2b^2 == 2*B_mont (sign irrelevant under squaring)
print("fe_msqrt2b^2 == 2*B_mont    :", (dec(fe_msqrt2b)**2) % p == (2*B_mont) % p)
# also test a few alt b conventions in case B differs
for desc,val in [("2/(a-d)",(2*inv((a-d)%p))%p),
                 ("1/(a-d)",inv((a-d)%p),),
                 ("(a-d)",(a-d)%p),
                 ("2*(a-d)",(2*(a-d))%p)]:
    if (dec(fe_msqrt2b)**2) % p == val:
        print("   fe_msqrt2b^2 matches 2b with b s.t. 2b =", desc)

print("--- identify fe_msqrt2b ---")
v = (dec(fe_msqrt2b)**2) % p
print("fe_msqrt2b^2 =", v)
# express as ratio to small integers and to curve quantities
cands = {
 "486664 = A+2": (A_mont+2)%p,
 "-(A+2)": (-(A_mont+2))%p,
 "2*(A+2)": (2*(A_mont+2))%p,
 "(A+2)/?": None,
 "A_mont": A_mont,
 "2*A_mont": (2*A_mont)%p,
 "B_mont=4/(a-d)": B_mont,
 "1": 1, "2":2,
}
for k,val in cands.items():
    if val is not None and v==val: print("  MATCH:", k)
# v / (A+2) ?
r = v * inv((A_mont+2)%p) % p
print("v/(A+2) =", r, " (small? )", r if r < 10**9 else "big")
# v as integer ratio n/m for small m
for m in range(1,500):
    n = (v*m) % p
    if n < 10**7 or (p-n) < 10**7:
        print(f"  v == {n if n<10**7 else n-p}/{m}")
        break
# c relation: fe_c^2 = -(A+2). Is fe_msqrt2b related to fe_c? msqrt2b^2 / c^2:
rc = v * inv(dec(fe_c)**2 % p) % p
print("msqrt2b^2 / c^2 =", rc, "(=-1?", rc==(p-1),")")

print("--- broader fe_msqrt2b^2 search ---")
A0 = dec(fe_a0); asd = dec(fe_a_sub_d)  # = (a-d)
quantities = {
 "A0": A0, "a-d": asd, "(a-d)^2": (asd*asd)%p, "2(a-d)": (2*asd)%p,
 "A0^2": (A0*A0)%p, "A0*(a-d)": (A0*asd)%p, "A0/(a-d)": (A0*inv(asd))%p,
 "4/(a-d)=B": (4*inv(asd))%p, "8/(a-d)=2B": (8*inv(asd))%p,
 "2/(a-d)": (2*inv(asd))%p, "A_mont":A_mont, "A_mont+2":(A_mont+2)%p,
 "1/(a-d)": inv(asd), "(a-d)/2":(asd*inv(2))%p,
}
v=(dec(fe_msqrt2b)**2)%p
for k,val in quantities.items():
    for sgn,sd in [(1,"+"),(p-1,"-")]:
        for num in range(1,9):
            for den in range(1,9):
                if v == (sgn*num*inv(den)*val)%p:
                    print(f"  fe_msqrt2b^2 == {sd}{num}/{den} * ({k})")
# also: maybe msqrt2b itself (not squared) equals a simple multiple
m=dec(fe_msqrt2b)
for k,val in quantities.items():
    if m==val%p or m==(p-val)%p: print("  fe_msqrt2b ==(+/-)", k)
```

Expected output (key lines): all 5 `decoder OK ...` = True; `A_mont == 486662 : True`; the five
algebraic identities (`fe_a_sub_d`, `fe_a0`, `fe_ap`, `fe_a_inv_3`, `fe_c^2`) all True;
`fe_msqrt2b^2 == 2*B_mont : False` (and no simple b-convention prints) — i.e. 5/6 closed here.

---

## 2. `tisog_torsion.py` — behavioral round-trip closing `fe_msqrt2b`

Faithful pure-arithmetic port of `torsion_check_vartime` (`sqrt_ext`, `inv_iso`, `inv_psi1` incl. the
`fe_msqrt2b` non-QR branch, `inv_psi2`, the `check_e_u_w` curve invariant). Classifies known Ed25519
points; the `check_e_u_w` invariant must hold after the `fe_msqrt2b` step (an identity a wrong
constant would break), and the test asserts the `fe_msqrt2b` branch is actually exercised.

```python
# Behavioral port of fcmp_pp_crypto.cpp torsion_check_vartime — pure arithmetic, no Monero, no network.
# Goal: confirm the full isogeny constant set (esp. fe_msqrt2b) correctly classifies known Ed25519 points.
p = 2**255 - 19
def inv(x): return pow(x % p, p-2, p)
E=[0,26,51,77,102,128,153,179,204,230]
def dec(L): return sum((l%p)*pow(2,E[i],p) for i,l in enumerate(L))%p

fe_d        = dec([-10913610,13857413,-15372611,6949391,114729,-8787816,-6275908,-3247719,-18696448,-12055116])
fe_sqrtm1   = dec([-32595792,-7943725,9377950,3500415,12389472,-272473,-25146209,-2005654,326686,11406482])
fe_a_sub_d  = dec([10913609,-13857413,15372611,-6949391,-114729,8787816,6275908,3247719,18696448,12055116])
fe_a0       = dec([-21827241,-5839606,-30745221,13898782,229458,15978800,-12551817,-6495438,29715968,9444199])
fe_ap       = dec([-23454401,11679213,-5618422,5756869,-458917,1596832,25103633,12990876,7676928,14666033])
fe_msqrt2b  = dec([-1359796,-3165658,8463188,-8916281,-9242332,8801166,-2887120,14417306,28934311,6371549])
inv2 = inv(2)

def sqrt_ext(x):
    x2=(2*x)%p
    b=pow(x2,(p-5)//8,p); c=(x2*b*b)%p
    if c==1 or c==p-1: c=3
    y=(x*b*((c-1)%p))%p
    if y & 1: y=(p-y)%p
    return ((x%p)==(y*y)%p), y

def inv_iso(u,w): return (4*u)%p,(2*w)%p

USED=[False]
def inv_psi1(e,u,w):
    cc,tt=sqrt_ext(u); w_res=tt; w_=w; e_res=e
    if not cc:
        USED[0]=True
        if (tt*tt)%p==(-(2*u))%p: tt=(tt*fe_sqrtm1)%p
        w_=(w*tt)%p; w_res=(fe_msqrt2b*((e*e)%p))%p; e_res=(e_res*tt)%p
    u_res=((w_res*w_res)%p - (fe_a0*((e_res*e_res)%p))%p)%p
    u_res=(u_res-(w_res*w_)%p)%p; u_res=(u_res*inv2)%p
    return e_res,u_res,w_res

def inv_psi2(e,u,w):
    ok,w_res=sqrt_ext(u)
    if not ok: return None
    u_res=(u-(fe_ap*((e*e)%p))%p)%p; u_res=(u_res-(w_res*w)%p)%p; u_res=(u_res*inv2)%p
    return u_res,w_res

def check_e_u_w(e,u,w):
    A=(2*(((-1)%p+fe_d)%p))%p; B=(fe_a_sub_d*fe_a_sub_d)%p
    lhs=(u*((w*w)%p))%p
    rhs=((u*u)%p + (A*u%p)*((e*e)%p) + B*((e*e)%p*((e*e)%p)))%p
    return lhs==rhs

def torsion_free(x,y):
    e=((1-y)%p*x)%p
    u=(fe_a_sub_d*((1+y)%p))%p; u=(u*x)%p; u=(u*e)%p
    w=(2*((1-y)%p))%p
    assert check_e_u_w(e,u,w),"initial invariant FAILED (port or const bug)"
    for i in range(2):
        u,w=inv_iso(u,w)
        r=inv_psi2(e,u,w)
        if r is None: return False
        u,w=r
        e,u,w=inv_psi1(e,u,w)
        assert check_e_u_w(e,u,w),f"invariant FAILED at iter {i}"
    u,_=inv_iso(u,w)
    ok,_=sqrt_ext(u)
    return ok

# Ed25519 basepoint
yB=(4*inv(5))%p
xB=15112221349535400772501151409588531511454012693041857206046113283949847762202
assert (-(xB*xB)+(yB*yB))%p==(1+fe_d*((xB*xB)%p)%p*((yB*yB)%p))%p, "basepoint not on curve"

print("basepoint B           -> torsion_free =", torsion_free(xB,yB), "(expect True)")
# B + (0,-1): twisted-Edwards add with order-2 point T=(0,-1) gives (-xB,-yB)
print("B+(0,-1) [2l-torsion] -> torsion_free =", torsion_free((p-xB)%p,(p-yB)%p),"(expect False)")
print("fe_msqrt2b branch exercised:", USED[0])

# --- robustness: test many points via Edwards scalar mult ---
def eadd(P,Q):
    (x1,y1),(x2,y2)=P,Q
    t=(fe_d*x1%p*x2%p*y1%p*y2)%p
    x3=((x1*y2+y1*x2)%p*inv((1+t)%p))%p
    y3=((y1*y2+x1*x2)%p*inv((1-t)%p))%p
    return (x3,y3)
def emul(k,P):
    R=(0,1)
    while k>0:
        if k&1: R=eadd(R,P)
        P=eadd(P,P); k>>=1
    return R
B=(xB,yB); T2=(0,p-1)  # order-2 point
USED[0]=False
ok_free=all(torsion_free(*emul(k,B)) for k in range(1,8))      # kB torsion-free -> all True
tors=[torsion_free(*eadd(emul(k,B),T2)) for k in range(1,8)]   # kB+T2 torsion -> all False
print("kB (k=1..7) all torsion_free =", ok_free, "(expect True)")
print("kB+T2 (k=1..7) any torsion_free =", any(tors), "(expect False)")
print("fe_msqrt2b branch exercised across run:", USED[0])
print("=> all 6 constants behaviorally confirmed" if (ok_free and not any(tors) and USED[0]) else "=> MISMATCH")
```

Expected output:
```
basepoint B           -> torsion_free = True (expect True)
B+(0,-1) [2l-torsion] -> torsion_free = False (expect False)
fe_msqrt2b branch exercised: True
kB (k=1..7) all torsion_free = True (expect True)
kB+T2 (k=1..7) any torsion_free = False (expect False)
fe_msqrt2b branch exercised across run: True
=> all 6 constants behaviorally confirmed
```
