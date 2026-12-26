(function dartProgram(){function copyProperties(a,b){var s=Object.keys(a)
for(var r=0;r<s.length;r++){var q=s[r]
b[q]=a[q]}}function mixinPropertiesHard(a,b){var s=Object.keys(a)
for(var r=0;r<s.length;r++){var q=s[r]
if(!b.hasOwnProperty(q)){b[q]=a[q]}}}function mixinPropertiesEasy(a,b){Object.assign(b,a)}var z=function(){var s=function(){}
s.prototype={p:{}}
var r=new s()
if(!(Object.getPrototypeOf(r)&&Object.getPrototypeOf(r).p===s.prototype.p))return false
try{if(typeof navigator!="undefined"&&typeof navigator.userAgent=="string"&&navigator.userAgent.indexOf("Chrome/")>=0)return true
if(typeof version=="function"&&version.length==0){var q=version()
if(/^\d+\.\d+\.\d+\.\d+$/.test(q))return true}}catch(p){}return false}()
function inherit(a,b){a.prototype.constructor=a
a.prototype["$i"+a.name]=a
if(b!=null){if(z){Object.setPrototypeOf(a.prototype,b.prototype)
return}var s=Object.create(b.prototype)
copyProperties(a.prototype,s)
a.prototype=s}}function inheritMany(a,b){for(var s=0;s<b.length;s++){inherit(b[s],a)}}function mixinEasy(a,b){mixinPropertiesEasy(b.prototype,a.prototype)
a.prototype.constructor=a}function mixinHard(a,b){mixinPropertiesHard(b.prototype,a.prototype)
a.prototype.constructor=a}function lazy(a,b,c,d){var s=a
a[b]=s
a[c]=function(){if(a[b]===s){a[b]=d()}a[c]=function(){return this[b]}
return a[b]}}function lazyFinal(a,b,c,d){var s=a
a[b]=s
a[c]=function(){if(a[b]===s){var r=d()
if(a[b]!==s){A.BT(b)}a[b]=r}var q=a[b]
a[c]=function(){return q}
return q}}function makeConstList(a,b){if(b!=null)A.b(a,b)
a.$flags=7
return a}function convertToFastObject(a){function t(){}t.prototype=a
new t()
return a}function convertAllToFastObject(a){for(var s=0;s<a.length;++s){convertToFastObject(a[s])}}var y=0
function instanceTearOffGetter(a,b){var s=null
return a?function(c){if(s===null)s=A.rK(b)
return new s(c,this)}:function(){if(s===null)s=A.rK(b)
return new s(this,null)}}function staticTearOffGetter(a){var s=null
return function(){if(s===null)s=A.rK(a).prototype
return s}}var x=0
function tearOffParameters(a,b,c,d,e,f,g,h,i,j){if(typeof h=="number"){h+=x}return{co:a,iS:b,iI:c,rC:d,dV:e,cs:f,fs:g,fT:h,aI:i||0,nDA:j}}function installStaticTearOff(a,b,c,d,e,f,g,h){var s=tearOffParameters(a,true,false,c,d,e,f,g,h,false)
var r=staticTearOffGetter(s)
a[b]=r}function installInstanceTearOff(a,b,c,d,e,f,g,h,i,j){c=!!c
var s=tearOffParameters(a,false,c,d,e,f,g,h,i,!!j)
var r=instanceTearOffGetter(c,s)
a[b]=r}function setOrUpdateInterceptorsByTag(a){var s=v.interceptorsByTag
if(!s){v.interceptorsByTag=a
return}copyProperties(a,s)}function setOrUpdateLeafTags(a){var s=v.leafTags
if(!s){v.leafTags=a
return}copyProperties(a,s)}function updateTypes(a){var s=v.types
var r=s.length
s.push.apply(s,a)
return r}function updateHolder(a,b){copyProperties(b,a)
return a}var hunkHelpers=function(){var s=function(a,b,c,d,e){return function(f,g,h,i){return installInstanceTearOff(f,g,a,b,c,d,[h],i,e,false)}},r=function(a,b,c,d){return function(e,f,g,h){return installStaticTearOff(e,f,a,b,c,[g],h,d)}}
return{inherit:inherit,inheritMany:inheritMany,mixin:mixinEasy,mixinHard:mixinHard,installStaticTearOff:installStaticTearOff,installInstanceTearOff:installInstanceTearOff,_instance_0u:s(0,0,null,["$0"],0),_instance_1u:s(0,1,null,["$1"],0),_instance_2u:s(0,2,null,["$2"],0),_instance_0i:s(1,0,null,["$0"],0),_instance_1i:s(1,1,null,["$1"],0),_instance_2i:s(1,2,null,["$2"],0),_static_0:r(0,null,["$0"],0),_static_1:r(1,null,["$1"],0),_static_2:r(2,null,["$2"],0),makeConstList:makeConstList,lazy:lazy,lazyFinal:lazyFinal,updateHolder:updateHolder,convertToFastObject:convertToFastObject,updateTypes:updateTypes,setOrUpdateInterceptorsByTag:setOrUpdateInterceptorsByTag,setOrUpdateLeafTags:setOrUpdateLeafTags}}()
function initializeDeferredHunk(a){x=v.types.length
a(hunkHelpers,v,w,$)}var J={
rT(a,b,c,d){return{i:a,p:b,e:c,x:d}},
qe(a){var s,r,q,p,o,n="_$dart_js",m=a[v.dispatchPropertyName]
if(m==null)if($.rO==null){A.B2()
m=a[v.dispatchPropertyName]}if(m!=null){s=m.p
if(!1===s)return m.i
if(!0===s)return a
r=Object.getPrototypeOf(a)
if(s===r)return m.i
if(m.e===r)throw A.h(A.ui("Return interceptor for "+A.r(s(a,m))))}q=a.constructor
if(q==null)p=null
else{o=$.mZ
if(o==null)o=$.mZ=A.qd(n)
p=q[o]}if(p!=null)return p
p=A.Bd(a)
if(p!=null)return p
if(typeof a=="function")return B.bM
s=Object.getPrototypeOf(a)
if(s==null)return B.b0
if(s===Object.prototype)return B.b0
if(typeof q=="function"){o=$.mZ
if(o==null)o=$.mZ=A.qd(n)
Object.defineProperty(q,o,{value:B.ax,enumerable:false,writable:true,configurable:true})
return B.ax}return B.ax},
tG(a,b){if(a<0||a>4294967295)throw A.h(A.ag(a,0,4294967295,"length",null))
return J.xb(new Array(a),b)},
r1(a,b){if(a<0)throw A.h(A.aG("Length must be a non-negative integer: "+a,null))
return A.b(new Array(a),b.j("n<0>"))},
tF(a,b){if(a<0)throw A.h(A.aG("Length must be a non-negative integer: "+a,null))
return A.b(new Array(a),b.j("n<0>"))},
xb(a,b){var s=A.b(a,b.j("n<0>"))
s.$flags=1
return s},
xc(a,b){return J.wi(a,b)},
tH(a){if(a<256)switch(a){case 9:case 10:case 11:case 12:case 13:case 32:case 133:case 160:return!0
default:return!1}switch(a){case 5760:case 8192:case 8193:case 8194:case 8195:case 8196:case 8197:case 8198:case 8199:case 8200:case 8201:case 8202:case 8232:case 8233:case 8239:case 8287:case 12288:case 65279:return!0
default:return!1}},
tI(a,b){var s,r
for(s=a.length;b<s;){r=a.charCodeAt(b)
if(r!==32&&r!==13&&!J.tH(r))break;++b}return b},
tJ(a,b){var s,r,q
for(s=a.length;b>0;b=r){r=b-1
if(!(r<s))return A.a(a,r)
q=a.charCodeAt(r)
if(q!==32&&q!==13&&!J.tH(q))break}return b},
az(a){if(typeof a=="number"){if(Math.floor(a)==a)return J.dg.prototype
return J.e4.prototype}if(typeof a=="string")return J.cb.prototype
if(a==null)return J.e3.prototype
if(typeof a=="boolean")return J.e2.prototype
if(Array.isArray(a))return J.n.prototype
if(typeof a!="object"){if(typeof a=="function")return J.bM.prototype
if(typeof a=="symbol")return J.cD.prototype
if(typeof a=="bigint")return J.cC.prototype
return a}if(a instanceof A.m)return a
return J.qe(a)},
l(a){if(typeof a=="string")return J.cb.prototype
if(a==null)return a
if(Array.isArray(a))return J.n.prototype
if(typeof a!="object"){if(typeof a=="function")return J.bM.prototype
if(typeof a=="symbol")return J.cD.prototype
if(typeof a=="bigint")return J.cC.prototype
return a}if(a instanceof A.m)return a
return J.qe(a)},
S(a){if(a==null)return a
if(Array.isArray(a))return J.n.prototype
if(typeof a!="object"){if(typeof a=="function")return J.bM.prototype
if(typeof a=="symbol")return J.cD.prototype
if(typeof a=="bigint")return J.cC.prototype
return a}if(a instanceof A.m)return a
return J.qe(a)},
AQ(a){if(typeof a=="number"){if(Math.floor(a)==a)return J.dg.prototype
return J.e4.prototype}if(a==null)return a
if(!(a instanceof A.m))return J.bz.prototype
return a},
AR(a){if(typeof a=="number")return J.cB.prototype
if(a==null)return a
if(!(a instanceof A.m))return J.bz.prototype
return a},
AS(a){if(typeof a=="number")return J.cB.prototype
if(typeof a=="string")return J.cb.prototype
if(a==null)return a
if(!(a instanceof A.m))return J.bz.prototype
return a},
AT(a){if(typeof a=="string")return J.cb.prototype
if(a==null)return a
if(!(a instanceof A.m))return J.bz.prototype
return a},
cr(a){if(a==null)return a
if(typeof a!="object"){if(typeof a=="function")return J.bM.prototype
if(typeof a=="symbol")return J.cD.prototype
if(typeof a=="bigint")return J.cC.prototype
return a}if(a instanceof A.m)return a
return J.qe(a)},
AU(a){if(a==null)return a
if(!(a instanceof A.m))return J.bz.prototype
return a},
j(a,b){if(a==null)return b==null
if(typeof a!="object")return b!=null&&a===b
return J.az(a).G(a,b)},
wa(a){if(typeof a=="number")return-a
return J.AQ(a).dO(a)},
F(a,b){if(typeof b==="number")if(Array.isArray(a)||typeof a=="string"||A.vu(a,a[v.dispatchPropertyName]))if(b>>>0===b&&b<a.length)return a[b]
return J.l(a).h(a,b)},
fh(a,b,c){if(typeof b==="number")if((Array.isArray(a)||A.vu(a,a[v.dispatchPropertyName]))&&!(a.$flags&2)&&b>>>0===b&&b<a.length)return a[b]=c
return J.S(a).m(a,b,c)},
fi(a,b){return J.S(a).A(a,b)},
t_(a,b){return J.AT(a).dm(a,b)},
iC(a,b){return J.S(a).aa(a,b)},
wb(a,b,c){return J.cr(a).fg(a,b,c)},
wc(a,b,c){return J.cr(a).fh(a,b,c)},
wd(a,b,c){return J.cr(a).fi(a,b,c)},
we(a,b,c){return J.cr(a).fj(a,b,c)},
wf(a,b,c){return J.cr(a).fk(a,b,c)},
wg(a,b,c){return J.cr(a).fl(a,b,c)},
wh(a,b,c){return J.cr(a).fm(a,b,c)},
bd(a,b){return J.S(a).cj(a,b)},
wi(a,b){return J.AS(a).a1(a,b)},
t0(a,b){return J.l(a).t(a,b)},
dI(a,b){return J.S(a).T(a,b)},
t1(a,b){return J.S(a).a4(a,b)},
qT(a,b){return J.S(a).Y(a,b)},
qU(a){return J.cr(a).gaJ(a)},
iD(a){return J.S(a).gq(a)},
W(a){return J.az(a).gR(a)},
d4(a){return J.l(a).gC(a)},
iE(a){return J.l(a).gK(a)},
D(a){return J.S(a).gn(a)},
qV(a){return J.S(a).gF(a)},
J(a){return J.l(a).gi(a)},
t2(a){return J.cr(a).gfM(a)},
t3(a){return J.az(a).gW(a)},
wj(a,b,c){return J.S(a).bI(a,b,c)},
wk(a,b){return J.S(a).aj(a,b)},
iF(a,b,c){return J.S(a).aY(a,b,c)},
wl(a,b){return J.AU(a).U(a,b)},
wm(a,b){return J.l(a).si(a,b)},
wn(a,b,c,d,e){return J.S(a).a0(a,b,c,d,e)},
ct(a,b){return J.S(a).V(a,b)},
wo(a,b){return J.S(a).a3(a,b)},
fj(a,b){return J.S(a).an(a,b)},
t4(a){return J.AR(a).D(a)},
t5(a){return J.S(a).fX(a)},
t6(a){return J.S(a).fY(a)},
bk(a){return J.az(a).p(a)},
t7(a,b){return J.S(a).dK(a,b)},
U:function U(){},
e2:function e2(){},
e3:function e3(){},
e6:function e6(){},
cc:function cc(){},
he:function he(){},
bz:function bz(){},
bM:function bM(){},
cC:function cC(){},
cD:function cD(){},
n:function n(a){this.$ti=a},
fZ:function fZ(){},
jX:function jX(a){this.$ti=a},
bl:function bl(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
cB:function cB(){},
dg:function dg(){},
e4:function e4(){},
cb:function cb(){}},A={r2:function r2(){},
d7(a,b,c){if(t.O.b(a))return new A.eA(a,b.j("@<0>").X(c).j("eA<1,2>"))
return new A.cu(a,b.j("@<0>").X(c).j("cu<1,2>"))},
tM(a){return new A.bu("Field '"+a+"' has been assigned during initialization.")},
xf(a){return new A.bu("Field '"+a+"' has not been initialized.")},
h1(a){return new A.bu("Local '"+a+"' has not been initialized.")},
xe(a){return new A.bu("Field '"+a+"' has already been initialized.")},
a9(a,b){a=a+b&536870911
a=a+((a&524287)<<10)&536870911
return a^a>>>6},
dq(a){a=a+((a&67108863)<<3)&536870911
a^=a>>>11
return a+((a&16383)<<15)&536870911},
ue(a,b,c){return A.dq(A.a9(A.a9(c,a),b))},
bB(a,b,c){return a},
rQ(a){var s,r
for(s=$.b1.length,r=0;r<s;++r)if(a===$.b1[r])return!0
return!1},
aX(a,b,c,d){A.aj(b,"start")
if(c!=null){A.aj(c,"end")
if(b>c)A.Z(A.ag(b,0,c,"start",null))}return new A.bT(a,b,c,d.j("bT<0>"))},
kB(a,b,c,d){if(t.O.b(a))return new A.dR(a,b,c.j("@<0>").X(d).j("dR<1,2>"))
return new A.cF(a,b,c.j("@<0>").X(d).j("cF<1,2>"))},
uf(a,b,c){var s="takeCount"
A.c6(b,s)
A.aj(b,s)
if(t.O.b(a))return new A.dS(a,b,c.j("dS<0>"))
return new A.cR(a,b,c.j("cR<0>"))},
u9(a,b,c){var s="count"
if(t.O.b(a)){A.c6(b,s)
A.aj(b,s)
return new A.dc(a,b,c.j("dc<0>"))}A.c6(b,s)
A.aj(b,s)
return new A.bS(a,b,c.j("bS<0>"))},
jT(a,b,c){return new A.cy(a,b,c.j("cy<0>"))},
ai(){return new A.ch("No element")},
tE(){return new A.ch("Too few elements")},
cm:function cm(){},
fw:function fw(a,b){this.a=a
this.$ti=b},
cu:function cu(a,b){this.a=a
this.$ti=b},
eA:function eA(a,b){this.a=a
this.$ti=b},
ey:function ey(){},
bE:function bE(a,b){this.a=a
this.$ti=b},
cv:function cv(a,b){this.a=a
this.$ti=b},
iW:function iW(a,b){this.a=a
this.b=b},
iV:function iV(a){this.a=a},
bu:function bu(a){this.a=a},
bo:function bo(a){this.a=a},
qs:function qs(){},
l9:function l9(){},
v:function v(){},
a0:function a0(){},
bT:function bT(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.$ti=d},
ad:function ad(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
cF:function cF(a,b,c){this.a=a
this.b=b
this.$ti=c},
dR:function dR(a,b,c){this.a=a
this.b=b
this.$ti=c},
h5:function h5(a,b,c){var _=this
_.a=null
_.b=a
_.c=b
_.$ti=c},
aT:function aT(a,b,c){this.a=a
this.b=b
this.$ti=c},
aY:function aY(a,b,c){this.a=a
this.b=b
this.$ti=c},
hF:function hF(a,b){this.a=a
this.b=b},
cR:function cR(a,b,c){this.a=a
this.b=b
this.$ti=c},
dS:function dS(a,b,c){this.a=a
this.b=b
this.$ti=c},
hn:function hn(a,b,c){this.a=a
this.b=b
this.$ti=c},
bS:function bS(a,b,c){this.a=a
this.b=b
this.$ti=c},
dc:function dc(a,b,c){this.a=a
this.b=b
this.$ti=c},
hk:function hk(a,b){this.a=a
this.b=b},
dT:function dT(a){this.$ti=a},
fK:function fK(){},
bX:function bX(a,b){this.a=a
this.$ti=b},
ds:function ds(a,b){this.a=a
this.$ti=b},
bL:function bL(a,b,c){this.a=a
this.b=b
this.$ti=c},
cy:function cy(a,b,c){this.a=a
this.b=b
this.$ti=c},
ca:function ca(a,b){this.a=a
this.b=b
this.c=-1},
dZ:function dZ(){},
hB:function hB(){},
dr:function dr(){},
as:function as(a,b){this.a=a
this.$ti=b},
ly:function ly(){},
f3:function f3(){},
wB(){throw A.h(A.ay("Cannot modify unmodifiable Map"))},
wC(){throw A.h(A.ay("Cannot modify constant Set"))},
vM(a){var s=A.vL(a)
if(s!=null)return s
return"minified:"+a},
vu(a,b){var s
if(b!=null){s=b.x
if(s!=null)return s}return t.dX.b(a)},
r(a){var s
if(typeof a=="string")return a
if(typeof a=="number"){if(a!==0)return""+a}else if(!0===a)return"true"
else if(!1===a)return"false"
else if(a==null)return"null"
s=J.bk(a)
return s},
dp(a){var s,r=$.u_
if(r==null)r=$.u_=Symbol("identityHashCode")
s=a[r]
if(s==null){s=Math.random()*0x3fffffff|0
a[r]=s}return s},
xT(a,b){var s,r,q,p,o,n=null,m=/^\s*[+-]?((0x[a-f0-9]+)|(\d+)|([a-z0-9]+))\s*$/i.exec(a)
if(m==null)return n
if(3>=m.length)return A.a(m,3)
s=m[3]
if(b<2||b>36)throw A.h(A.ag(b,2,36,"radix",n))
if(b===10&&s!=null)return parseInt(a,10)
if(b<10||s==null){r=b<=10?47+b:86+b
q=m[1]
for(p=q.length,o=0;o<p;++o)if((q.charCodeAt(o)|32)>r)return n}return parseInt(a,b)},
a8(a){var s,r
if(!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(a))return null
s=parseFloat(a)
if(isNaN(s)){r=B.d.bF(a)
if(r==="NaN"||r==="+NaN"||r==="-NaN")return s
return null}return s},
hf(a){var s,r,q,p
if(a instanceof A.m)return A.b0(A.aJ(a),null)
s=J.az(a)
if(s===B.bL||s===B.bN||t.cx.b(a)){r=B.aD(a)
if(r!=="Object"&&r!=="")return r
q=a.constructor
if(typeof q=="function"){p=q.name
if(typeof p=="string"&&p!=="Object"&&p!=="")return p}}return A.b0(A.aJ(a),null)},
u0(a){var s,r,q
if(a==null||typeof a=="number"||A.V(a))return J.bk(a)
if(typeof a=="string")return JSON.stringify(a)
if(a instanceof A.cw)return a.p(0)
if(a instanceof A.dy)return a.f8(!0)
s=$.w6()
for(r=0;r<1;++r){q=s[r].l9(a)
if(q!=null)return q}return"Instance of '"+A.hf(a)+"'"},
tZ(a){var s,r,q,p,o=a.length
if(o<=500)return String.fromCharCode.apply(null,a)
for(s="",r=0;r<o;r=q){q=r+500
p=q<o?q:o
s+=String.fromCharCode.apply(null,a.slice(r,p))}return s},
xU(a){var s,r,q,p=A.b([],t.t)
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.i)(a),++r){q=a[r]
if(!A.b9(q))throw A.h(A.c2(q))
if(q<=65535)p.push(q)
else if(q<=1114111){p.push(55296+(B.a.L(q-65536,10)&1023))
p.push(56320+(q&1023))}else throw A.h(A.c2(q))}return A.tZ(p)},
u1(a){var s,r,q
for(s=a.length,r=0;r<s;++r){q=a[r]
if(!A.b9(q))throw A.h(A.c2(q))
if(q<0)throw A.h(A.c2(q))
if(q>65535)return A.xU(a)}return A.tZ(a)},
xV(a,b,c){var s,r,q,p
if(c<=500&&b===0&&c===a.length)return String.fromCharCode.apply(null,a)
for(s=b,r="";s<c;s=q){q=s+500
p=q<c?q:c
r+=String.fromCharCode.apply(null,a.subarray(s,p))}return r},
G(a){var s
if(0<=a){if(a<=65535)return String.fromCharCode(a)
if(a<=1114111){s=a-65536
return String.fromCharCode((B.a.L(s,10)|55296)>>>0,s&1023|56320)}}throw A.h(A.ag(a,0,1114111,null,null))},
dn(a){if(a.date===void 0)a.date=new Date(a.a)
return a.date},
xS(a){var s=A.dn(a).getUTCFullYear()+0
return s},
xQ(a){var s=A.dn(a).getUTCMonth()+1
return s},
xM(a){var s=A.dn(a).getUTCDate()+0
return s},
xN(a){var s=A.dn(a).getUTCHours()+0
return s},
xP(a){var s=A.dn(a).getUTCMinutes()+0
return s},
xR(a){var s=A.dn(a).getUTCSeconds()+0
return s},
xO(a){var s=A.dn(a).getUTCMilliseconds()+0
return s},
xL(a){var s=a.$thrownJsError
if(s==null)return null
return A.bj(s)},
u2(a,b){var s
if(a.$thrownJsError==null){s=new Error()
A.am(a,s)
a.$thrownJsError=s
s.stack=b.p(0)}},
ae(a){throw A.h(A.c2(a))},
a(a,b){if(a==null)J.J(a)
throw A.h(A.q4(a,b))},
q4(a,b){var s,r="index"
if(!A.b9(b))return new A.be(!0,b,r,null)
s=J.J(a)
if(b<0||b>=s)return A.jS(b,s,a,r)
return A.u3(b,r)},
AE(a,b,c){if(a<0||a>c)return A.ag(a,0,c,"start",null)
if(b!=null)if(b<a||b>c)return A.ag(b,a,c,"end",null)
return new A.be(!0,b,"end",null)},
c2(a){return new A.be(!0,a,null,null)},
rJ(a){return a},
h(a){return A.am(a,new Error())},
am(a,b){var s
if(a==null)a=new A.bV()
b.dartException=a
s=A.BX
if("defineProperty" in Object){Object.defineProperty(b,"message",{get:s})
b.name=""}else b.toString=s
return b},
BX(){return J.bk(this.dartException)},
Z(a,b){throw A.am(a,b==null?new Error():b)},
q(a,b,c){var s
if(b==null)b=0
if(c==null)c=0
s=Error()
A.Z(A.z7(a,b,c),s)},
z7(a,b,c){var s,r,q,p,o,n,m,l,k
if(typeof b=="string")s=b
else{r="[]=;add;removeWhere;retainWhere;removeRange;setRange;setInt8;setInt16;setInt32;setUint8;setUint16;setUint32;setFloat32;setFloat64".split(";")
q=r.length
p=b
if(p>q){c=p/q|0
p%=q}s=r[p]}o=typeof c=="string"?c:"modify;remove from;add to".split(";")[c]
n=t.j.b(a)?"list":"ByteData"
m=a.$flags|0
l="a "
if((m&4)!==0)k="constant "
else if((m&2)!==0){k="unmodifiable "
l="an "}else k=(m&1)!==0?"fixed-length ":""
return new A.et("'"+s+"': Cannot "+o+" "+l+k+n)},
i(a){throw A.h(A.a3(a))},
bW(a){var s,r,q,p,o,n
a=A.vE(a.replace(String({}),"$receiver$"))
s=a.match(/\\\$[a-zA-Z]+\\\$/g)
if(s==null)s=A.b([],t.s)
r=s.indexOf("\\$arguments\\$")
q=s.indexOf("\\$argumentsExpr\\$")
p=s.indexOf("\\$expr\\$")
o=s.indexOf("\\$method\\$")
n=s.indexOf("\\$receiver\\$")
return new A.m5(a.replace(new RegExp("\\\\\\$arguments\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$argumentsExpr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$expr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$method\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$receiver\\\\\\$","g"),"((?:x|[^x])*)"),r,q,p,o,n)},
m6(a){return function($expr$){var $argumentsExpr$="$arguments$"
try{$expr$.$method$($argumentsExpr$)}catch(s){return s.message}}(a)},
uh(a){return function($expr$){try{$expr$.$method$}catch(s){return s.message}}(a)},
r3(a,b){var s=b==null,r=s?null:b.method
return new A.h_(a,r,s?null:b.receiver)},
aq(a){if(a==null)return new A.kK(a)
if(a instanceof A.dU)return A.cs(a,a.a)
if(typeof a!=="object")return a
if("dartException" in a)return A.cs(a,a.dartException)
return A.Ad(a)},
cs(a,b){if(t.R.b(b))if(b.$thrownJsError==null)b.$thrownJsError=a
return b},
Ad(a){var s,r,q,p,o,n,m,l,k,j,i,h,g
if(!("message" in a))return a
s=a.message
if("number" in a&&typeof a.number=="number"){r=a.number
q=r&65535
if((B.a.L(r,16)&8191)===10)switch(q){case 438:return A.cs(a,A.r3(A.r(s)+" (Error "+q+")",null))
case 445:case 5007:A.r(s)
return A.cs(a,new A.ei())}}if(a instanceof TypeError){p=$.vQ()
o=$.vR()
n=$.vS()
m=$.vT()
l=$.vW()
k=$.vX()
j=$.vV()
$.vU()
i=$.vZ()
h=$.vY()
g=p.aw(s)
if(g!=null)return A.cs(a,A.r3(s,g))
else{g=o.aw(s)
if(g!=null){g.method="call"
return A.cs(a,A.r3(s,g))}else if(n.aw(s)!=null||m.aw(s)!=null||l.aw(s)!=null||k.aw(s)!=null||j.aw(s)!=null||m.aw(s)!=null||i.aw(s)!=null||h.aw(s)!=null)return A.cs(a,new A.ei())}return A.cs(a,new A.hA(typeof s=="string"?s:""))}if(a instanceof RangeError){if(typeof s=="string"&&s.indexOf("call stack")!==-1)return new A.en()
s=function(b){try{return String(b)}catch(f){}return null}(a)
return A.cs(a,new A.be(!1,null,null,typeof s=="string"?s.replace(/^RangeError:\s*/,""):s))}if(typeof InternalError=="function"&&a instanceof InternalError)if(typeof s=="string"&&s==="too much recursion")return new A.en()
return a},
bj(a){var s
if(a instanceof A.dU)return a.b
if(a==null)return new A.eV(a)
s=a.$cachedTrace
if(s!=null)return s
s=new A.eV(a)
if(typeof a==="object")a.$cachedTrace=s
return s},
dG(a){if(a==null)return J.W(a)
if(typeof a=="object")return A.dp(a)
return J.W(a)},
Au(a){if(typeof a=="number")return B.b.gR(a)
if(a instanceof A.ip)return A.dp(a)
if(a instanceof A.dy)return a.gR(a)
if(a instanceof A.ly)return a.gR(0)
return A.dG(a)},
vp(a,b){var s,r,q,p=a.length
for(s=0;s<p;s=q){r=s+1
q=r+1
b.m(0,a[s],a[r])}return b},
zo(a,b,c,d,e,f){switch(b){case 0:return a.$0()
case 1:return a.$1(c)
case 2:return a.$2(c,d)
case 3:return a.$3(c,d,e)
case 4:return a.$4(c,d,e,f)}throw A.h(new A.mF("Unsupported number of arguments for wrapped closure"))},
dE(a,b){var s=a.$identity
if(!!s)return s
s=A.Av(a,b)
a.$identity=s
return s},
Av(a,b){var s
switch(b){case 0:s=a.$0
break
case 1:s=a.$1
break
case 2:s=a.$2
break
case 3:s=a.$3
break
case 4:s=a.$4
break
default:s=null}if(s!=null)return s.bind(a)
return function(c,d,e){return function(f,g,h,i){return e(c,d,f,g,h,i)}}(a,b,A.zo)},
wA(a2){var s,r,q,p,o,n,m,l,k,j,i=a2.co,h=a2.iS,g=a2.iI,f=a2.nDA,e=a2.aI,d=a2.fs,c=a2.cs,b=d[0],a=c[0],a0=i[b],a1=a2.fT
a1.toString
s=h?Object.create(new A.le().constructor.prototype):Object.create(new A.dJ(null,null).constructor.prototype)
s.$initialize=s.constructor
r=h?function static_tear_off(){this.$initialize()}:function tear_off(a3,a4){this.$initialize(a3,a4)}
s.constructor=r
r.prototype=s
s.$_name=b
s.$_target=a0
q=!h
if(q)p=A.te(b,a0,g,f)
else{s.$static_name=b
p=a0}s.$S=A.ww(a1,h,g)
s[a]=p
for(o=p,n=1;n<d.length;++n){m=d[n]
if(typeof m=="string"){l=i[m]
k=m
m=l}else k=""
j=c[n]
if(j!=null){if(q)m=A.te(k,m,g,f)
s[j]=m}if(n===e)o=m}s.$C=o
s.$R=a2.rC
s.$D=a2.dV
return r},
ww(a,b,c){if(typeof a=="number")return a
if(typeof a=="string"){if(b)throw A.h("Cannot compute signature for static tearoff.")
return function(d,e){return function(){return e(this,d)}}(a,A.wt)}throw A.h("Error in functionType of tearoff")},
wx(a,b,c,d){var s=A.tc
switch(b?-1:a){case 0:return function(e,f){return function(){return f(this)[e]()}}(c,s)
case 1:return function(e,f){return function(g){return f(this)[e](g)}}(c,s)
case 2:return function(e,f){return function(g,h){return f(this)[e](g,h)}}(c,s)
case 3:return function(e,f){return function(g,h,i){return f(this)[e](g,h,i)}}(c,s)
case 4:return function(e,f){return function(g,h,i,j){return f(this)[e](g,h,i,j)}}(c,s)
case 5:return function(e,f){return function(g,h,i,j,k){return f(this)[e](g,h,i,j,k)}}(c,s)
default:return function(e,f){return function(){return e.apply(f(this),arguments)}}(d,s)}},
te(a,b,c,d){if(c)return A.wz(a,b,d)
return A.wx(b.length,d,a,b)},
wy(a,b,c,d){var s=A.tc,r=A.wu
switch(b?-1:a){case 0:throw A.h(new A.hh("Intercepted function with no arguments."))
case 1:return function(e,f,g){return function(){return f(this)[e](g(this))}}(c,r,s)
case 2:return function(e,f,g){return function(h){return f(this)[e](g(this),h)}}(c,r,s)
case 3:return function(e,f,g){return function(h,i){return f(this)[e](g(this),h,i)}}(c,r,s)
case 4:return function(e,f,g){return function(h,i,j){return f(this)[e](g(this),h,i,j)}}(c,r,s)
case 5:return function(e,f,g){return function(h,i,j,k){return f(this)[e](g(this),h,i,j,k)}}(c,r,s)
case 6:return function(e,f,g){return function(h,i,j,k,l){return f(this)[e](g(this),h,i,j,k,l)}}(c,r,s)
default:return function(e,f,g){return function(){var q=[g(this)]
Array.prototype.push.apply(q,arguments)
return e.apply(f(this),q)}}(d,r,s)}},
wz(a,b,c){var s,r
if($.ta==null)$.ta=A.t9("interceptor")
if($.tb==null)$.tb=A.t9("receiver")
s=b.length
r=A.wy(s,c,a,b)
return r},
rK(a){return A.wA(a)},
wt(a,b){return A.f1(v.typeUniverse,A.aJ(a.a),b)},
tc(a){return a.a},
wu(a){return a.b},
t9(a){var s,r,q,p=new A.dJ("receiver","interceptor"),o=Object.getOwnPropertyNames(p)
o.$flags=1
s=o
for(o=s.length,r=0;r<o;++r){q=s[r]
if(p[q]===a)return q}throw A.h(A.aG("Field name "+a+" not found.",null))},
qd(a){return v.getIsolateTag(a)},
Cy(a,b,c){Object.defineProperty(a,b,{value:c,enumerable:false,writable:true,configurable:true})},
Bd(a){var s,r,q,p,o,n=$.vs.$1(a),m=$.q5[n]
if(m!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}s=$.qk[n]
if(s!=null)return s
r=v.interceptorsByTag[n]
if(r==null){q=$.vf.$2(a,n)
if(q!=null){m=$.q5[q]
if(m!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}s=$.qk[q]
if(s!=null)return s
r=v.interceptorsByTag[q]
n=q}}if(r==null)return null
s=r.prototype
p=n[0]
if(p==="!"){m=A.qq(s)
$.q5[n]=m
Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}if(p==="~"){$.qk[n]=s
return s}if(p==="-"){o=A.qq(s)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:o,enumerable:false,writable:true,configurable:true})
return o.i}if(p==="+")return A.vC(a,s)
if(p==="*")throw A.h(A.ui(n))
if(v.leafTags[n]===true){o=A.qq(s)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:o,enumerable:false,writable:true,configurable:true})
return o.i}else return A.vC(a,s)},
vC(a,b){var s=Object.getPrototypeOf(a)
Object.defineProperty(s,v.dispatchPropertyName,{value:J.rT(b,s,null,null),enumerable:false,writable:true,configurable:true})
return b},
qq(a){return J.rT(a,!1,null,!!a.$iaS)},
Bf(a,b,c){var s=b.prototype
if(v.leafTags[a]===true)return A.qq(s)
else return J.rT(s,c,null,null)},
B2(){if(!0===$.rO)return
$.rO=!0
A.B3()},
B3(){var s,r,q,p,o,n,m,l
$.q5=Object.create(null)
$.qk=Object.create(null)
A.B1()
s=v.interceptorsByTag
r=Object.getOwnPropertyNames(s)
if(typeof window!="undefined"){window
q=function(){}
for(p=0;p<r.length;++p){o=r[p]
n=$.vD.$1(o)
if(n!=null){m=A.Bf(o,s[o],n)
if(m!=null){Object.defineProperty(n,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
q.prototype=n}}}}for(p=0;p<r.length;++p){o=r[p]
if(/^[A-Za-z_]/.test(o)){l=s[o]
s["!"+o]=l
s["~"+o]=l
s["-"+o]=l
s["+"+o]=l
s["*"+o]=l}}},
B1(){var s,r,q,p,o,n,m=B.b9()
m=A.dD(B.ba,A.dD(B.bb,A.dD(B.aE,A.dD(B.aE,A.dD(B.bc,A.dD(B.bd,A.dD(B.be(B.aD),m)))))))
if(typeof dartNativeDispatchHooksTransformer!="undefined"){s=dartNativeDispatchHooksTransformer
if(typeof s=="function")s=[s]
if(Array.isArray(s))for(r=0;r<s.length;++r){q=s[r]
if(typeof q=="function")m=q(m)||m}}p=m.getTag
o=m.getUnknownTag
n=m.prototypeForTag
$.vs=new A.qh(p)
$.vf=new A.qi(o)
$.vD=new A.qj(n)},
dD(a,b){return a(b)||b},
yz(a,b){var s,r
for(s=0;s<a.length;++s){r=a[s]
if(!(s<b.length))return A.a(b,s)
if(!J.j(r,b[s]))return!1}return!0},
Ay(a,b){var s=b.length,r=v.rttc[""+s+";"+a]
if(r==null)return null
if(s===0)return r
if(s===r.length)return r.apply(null,b)
return r(b)},
tK(a,b,c,d,e,f){var s=b?"m":"",r=c?"":"i",q=d?"u":"",p=e?"s":"",o=function(g,h){try{return new RegExp(g,h)}catch(n){return n}}(a,s+r+q+p+f)
if(o instanceof RegExp)return o
throw A.h(A.bH("Illegal RegExp pattern ("+String(o)+")",a,null))},
BN(a,b,c){var s
if(typeof b=="string")return a.indexOf(b,c)>=0
else if(b instanceof A.e5){s=B.d.aA(a,c)
return b.b.test(s)}else return!J.t_(b,B.d.aA(a,c)).gC(0)},
AI(a){if(a.indexOf("$",0)>=0)return a.replace(/\$/g,"$$$$")
return a},
vE(a){if(/[[\]{}()*+?.\\^$|]/.test(a))return a.replace(/[[\]{}()*+?.\\^$|]/g,"\\$&")
return a},
qM(a,b,c){var s=A.BO(a,b,c)
return s},
BO(a,b,c){var s,r,q
if(b===""){if(a==="")return c
s=a.length
for(r=c,q=0;q<s;++q)r=r+a[q]+c
return r.charCodeAt(0)==0?r:r}if(a.indexOf(b,0)<0)return a
if(a.length<500||c.indexOf("$",0)>=0)return a.split(b).join(c)
return a.replace(new RegExp(A.vE(b),"g"),A.AI(c))},
qN(a,b,c,d){var s=a.indexOf(b,d)
if(s<0)return a
return A.BP(a,s,s+b.length,c)},
BP(a,b,c,d){return a.substring(0,b)+d+a.substring(c)},
f:function f(a,b){this.a=a
this.b=b},
d_:function d_(a,b){this.a=a
this.b=b},
Q:function Q(a,b,c){this.a=a
this.b=b
this.c=c},
i9:function i9(a,b,c){this.a=a
this.b=b
this.c=c},
ia:function ia(a,b,c){this.a=a
this.b=b
this.c=c},
eO:function eO(a,b,c){this.a=a
this.b=b
this.c=c},
ib:function ib(a,b,c){this.a=a
this.b=b
this.c=c},
ic:function ic(a,b,c){this.a=a
this.b=b
this.c=c},
aL:function aL(a){this.a=a},
eP:function eP(a){this.a=a},
eQ:function eQ(a){this.a=a},
id:function id(a){this.a=a},
ie:function ie(a){this.a=a},
db:function db(){},
ar:function ar(a,b,c){this.a=a
this.b=b
this.$ti=c},
cX:function cX(a,b){this.a=a
this.$ti=b},
cn:function cn(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
bI:function bI(a,b){this.a=a
this.$ti=b},
dM:function dM(){},
bp:function bp(a,b,c){this.a=a
this.b=b
this.$ti=c},
de:function de(a,b){this.a=a
this.$ti=b},
el:function el(){},
m5:function m5(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
ei:function ei(){},
h_:function h_(a,b,c){this.a=a
this.b=b
this.c=c},
hA:function hA(a){this.a=a},
kK:function kK(a){this.a=a},
dU:function dU(a,b){this.a=a
this.b=b},
eV:function eV(a){this.a=a
this.b=null},
cw:function cw(){},
iY:function iY(){},
iZ:function iZ(){},
lB:function lB(){},
le:function le(){},
dJ:function dJ(a,b){this.a=a
this.b=b},
hh:function hh(a){this.a=a},
b2:function b2(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
jY:function jY(a){this.a=a},
k7:function k7(a,b){var _=this
_.a=a
_.b=b
_.d=_.c=null},
aC:function aC(a,b){this.a=a
this.$ti=b},
h3:function h3(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
bf:function bf(a,b){this.a=a
this.$ti=b},
bP:function bP(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
bO:function bO(a,b){this.a=a
this.$ti=b},
h2:function h2(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
e7:function e7(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
cE:function cE(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
qh:function qh(a){this.a=a},
qi:function qi(a){this.a=a},
qj:function qj(a){this.a=a},
dy:function dy(){},
i6:function i6(){},
i7:function i7(){},
i8:function i8(){},
e5:function e5(a,b){var _=this
_.a=a
_.b=b
_.e=_.d=_.c=null},
i1:function i1(a){this.b=a},
hI:function hI(a,b,c){this.a=a
this.b=b
this.c=c},
hJ:function hJ(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
eo:function eo(a,b){this.a=a
this.c=b},
ik:function ik(a,b,c){this.a=a
this.b=b
this.c=c},
nB:function nB(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
BT(a){throw A.am(A.tM(a),new Error())},
e(){throw A.am(A.xf(""),new Error())},
an(){throw A.am(A.xe(""),new Error())},
bb(){throw A.am(A.tM(""),new Error())},
ul(){var s=new A.mA()
return s.b=s},
uq(a){var s=new A.mY(a)
return s.b=s},
mA:function mA(){this.b=null},
mY:function mY(a){this.b=null
this.c=a},
b_(a,b,c){},
N(a){var s,r,q,p,o
if(t.iy.b(a))return a
s=a.length
r=A.aa(s,null,!1,t.z)
for(q=a.length,p=0;p<q;++p){o=a[p]
if(!(p<s))return A.a(r,p)
r[p]=o}return r},
xu(a,b,c){A.b_(a,b,c)
return c==null?new DataView(a,b):new DataView(a,b,c)},
xv(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,4)
return new Float32Array(a,b,c)},
xw(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,8)
return new Float64Array(a,b,c)},
xx(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,4)
return new Int32Array(a,b,c)},
xy(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,2)
return new Uint16Array(a,b,c)},
xz(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,4)
return new Uint32Array(a,b,c)},
xA(a){return new Uint8Array(a)},
r6(a,b,c){A.b_(a,b,c)
return c==null?new Uint8Array(a,b):new Uint8Array(a,b,c)},
c1(a,b,c){if(a>>>0!==a||a>=c)throw A.h(A.q4(b,a))},
aZ(a,b,c){var s
if(!(a>>>0!==a))if(b==null)s=a>c
else s=b>>>0!==b||a>b||b>c
else s=!0
if(s)throw A.h(A.AE(a,b,c))
if(b==null)return c
return b},
dl:function dl(){},
dk:function dk(){},
ef:function ef(){},
nG:function nG(a){this.a=a},
h7:function h7(){},
dm:function dm(){},
cd:function cd(){},
aU:function aU(){},
cH:function cH(){},
cI:function cI(){},
h8:function h8(){},
cJ:function cJ(){},
h9:function h9(){},
cK:function cK(){},
cL:function cL(){},
eg:function eg(){},
ce:function ce(){},
eG:function eG(){},
eH:function eH(){},
eI:function eI(){},
eJ:function eJ(){},
r9(a,b){var s=b.c
return s==null?b.c=A.f_(a,"a_",[b.x]):s},
u7(a){var s=a.w
if(s===6||s===7)return A.u7(a.x)
return s===11||s===12},
xZ(a){return a.as},
ix(a,b){var s,r=b.length
for(s=0;s<r;++s)if(!a[s].b(b[s]))return!1
return!0},
aF(a){return A.nF(v.typeUniverse,a,!1)},
d1(a1,a2,a3,a4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=a2.w
switch(a0){case 5:case 1:case 2:case 3:case 4:return a2
case 6:s=a2.x
r=A.d1(a1,s,a3,a4)
if(r===s)return a2
return A.uC(a1,r,!0)
case 7:s=a2.x
r=A.d1(a1,s,a3,a4)
if(r===s)return a2
return A.uB(a1,r,!0)
case 8:q=a2.y
p=A.dC(a1,q,a3,a4)
if(p===q)return a2
return A.f_(a1,a2.x,p)
case 9:o=a2.x
n=A.d1(a1,o,a3,a4)
m=a2.y
l=A.dC(a1,m,a3,a4)
if(n===o&&l===m)return a2
return A.rl(a1,n,l)
case 10:k=a2.x
j=a2.y
i=A.dC(a1,j,a3,a4)
if(i===j)return a2
return A.uD(a1,k,i)
case 11:h=a2.x
g=A.d1(a1,h,a3,a4)
f=a2.y
e=A.A9(a1,f,a3,a4)
if(g===h&&e===f)return a2
return A.uA(a1,g,e)
case 12:d=a2.y
a4+=d.length
c=A.dC(a1,d,a3,a4)
o=a2.x
n=A.d1(a1,o,a3,a4)
if(c===d&&n===o)return a2
return A.rm(a1,n,c,!0)
case 13:b=a2.x
if(b<a4)return a2
a=a3[b-a4]
if(a==null)return a2
return a
default:throw A.h(A.fn("Attempted to substitute unexpected RTI kind "+a0))}},
dC(a,b,c,d){var s,r,q,p,o=b.length,n=A.nK(o)
for(s=!1,r=0;r<o;++r){q=b[r]
p=A.d1(a,q,c,d)
if(p!==q)s=!0
n[r]=p}return s?n:b},
Aa(a,b,c,d){var s,r,q,p,o,n,m=b.length,l=A.nK(m)
for(s=!1,r=0;r<m;r+=3){q=b[r]
p=b[r+1]
o=b[r+2]
n=A.d1(a,o,c,d)
if(n!==o)s=!0
l.splice(r,3,q,p,n)}return s?l:b},
A9(a,b,c,d){var s,r=b.a,q=A.dC(a,r,c,d),p=b.b,o=A.dC(a,p,c,d),n=b.c,m=A.Aa(a,n,c,d)
if(q===r&&o===p&&m===n)return b
s=new A.hU()
s.a=q
s.b=o
s.c=m
return s},
b(a,b){a[v.arrayRti]=b
return a},
rL(a){var s=a.$S
if(s!=null){if(typeof s=="number")return A.AX(s)
return a.$S()}return null},
B4(a,b){var s
if(A.u7(b))if(a instanceof A.cw){s=A.rL(a)
if(s!=null)return s}return A.aJ(a)},
aJ(a){if(a instanceof A.m)return A.C(a)
if(Array.isArray(a))return A.a2(a)
return A.rr(J.az(a))},
a2(a){var s=a[v.arrayRti],r=t.d2
if(s==null)return r
if(s.constructor!==r.constructor)return r
return s},
C(a){var s=a.$ti
return s!=null?s:A.rr(a)},
rr(a){var s=a.constructor,r=s.$ccache
if(r!=null)return r
return A.zl(a,s)},
zl(a,b){var s=a instanceof A.cw?Object.getPrototypeOf(Object.getPrototypeOf(a)).constructor:b,r=A.yJ(v.typeUniverse,s.name)
b.$ccache=r
return r},
AX(a){var s,r=v.types,q=r[a]
if(typeof q=="string"){s=A.nF(v.typeUniverse,q,!1)
r[a]=s
return s}return q},
AV(a){return A.bC(A.C(a))},
rF(a){var s
if(a instanceof A.dy)return a.ep()
s=a instanceof A.cw?A.rL(a):null
if(s!=null)return s
if(t.aJ.b(a))return J.t3(a).a
if(Array.isArray(a))return A.a2(a)
return A.aJ(a)},
bC(a){var s=a.r
return s==null?a.r=new A.ip(a):s},
AJ(a,b){var s,r,q=b,p=q.length
if(p===0)return t.aK
if(0>=p)return A.a(q,0)
s=A.f1(v.typeUniverse,A.rF(q[0]),"@<0>")
for(r=1;r<p;++r){if(!(r<q.length))return A.a(q,r)
s=A.uF(v.typeUniverse,s,A.rF(q[r]))}return A.f1(v.typeUniverse,s,a)},
bc(a){return A.bC(A.nF(v.typeUniverse,a,!1))},
zk(a){var s=this
s.b=A.A3(s)
return s.b(a)},
A3(a){var s,r,q,p
if(a===t.K)return A.zv
if(A.d2(a))return A.zz
s=a.w
if(s===6)return A.ze
if(s===1)return A.uZ
if(s===7)return A.zq
r=A.A2(a)
if(r!=null)return r
if(s===8){q=a.x
if(a.y.every(A.d2)){a.f="$i"+q
if(q==="p")return A.zt
if(a===t.m)return A.zs
return A.zy}}else if(s===10){p=A.Ay(a.x,a.y)
return p==null?A.uZ:p}return A.zc},
A2(a){if(a.w===8){if(a===t.S)return A.b9
if(a===t.i||a===t.cZ)return A.zu
if(a===t.N)return A.zx
if(a===t.y)return A.V}return null},
zj(a){var s=this,r=A.zb
if(A.d2(s))r=A.yT
else if(s===t.K)r=A.yS
else if(A.dF(s)){r=A.zd
if(s===t.aV)r=A.uJ
else if(s===t.bl)r=A.dA
else if(s===t.fU)r=A.yQ
else if(s===t.jh)r=A.ir
else if(s===t.jX)r=A.yR
else if(s===t.mU)r=A.rp}else if(s===t.S)r=A.H
else if(s===t.N)r=A.af
else if(s===t.y)r=A.rn
else if(s===t.cZ)r=A.a1
else if(s===t.i)r=A.ro
else if(s===t.m)r=A.uK
s.a=r
return s.a(a)},
zc(a){var s=this
if(a==null)return A.dF(s)
return A.B7(v.typeUniverse,A.B4(a,s),s)},
ze(a){if(a==null)return!0
return this.x.b(a)},
zy(a){var s,r=this
if(a==null)return A.dF(r)
s=r.f
if(a instanceof A.m)return!!a[s]
return!!J.az(a)[s]},
zt(a){var s,r=this
if(a==null)return A.dF(r)
if(typeof a!="object")return!1
if(Array.isArray(a))return!0
s=r.f
if(a instanceof A.m)return!!a[s]
return!!J.az(a)[s]},
zs(a){var s=this
if(a==null)return!1
if(typeof a=="object"){if(a instanceof A.m)return!!a[s.f]
return!0}if(typeof a=="function")return!0
return!1},
uY(a){if(typeof a=="object"){if(a instanceof A.m)return t.m.b(a)
return!0}if(typeof a=="function")return!0
return!1},
zb(a){var s=this
if(a==null){if(A.dF(s))return a}else if(s.b(a))return a
throw A.am(A.uT(a,s),new Error())},
zd(a){var s=this
if(a==null||s.b(a))return a
throw A.am(A.uT(a,s),new Error())},
uT(a,b){return new A.eY("TypeError: "+A.un(a,A.b0(b,null)))},
un(a,b){return A.fL(a)+": type '"+A.b0(A.rF(a),null)+"' is not a subtype of type '"+b+"'"},
b8(a,b){return new A.eY("TypeError: "+A.un(a,b))},
zq(a){var s=this
return s.x.b(a)||A.r9(v.typeUniverse,s).b(a)},
zv(a){return a!=null},
yS(a){if(a!=null)return a
throw A.am(A.b8(a,"Object"),new Error())},
zz(a){return!0},
yT(a){return a},
uZ(a){return!1},
V(a){return!0===a||!1===a},
rn(a){if(!0===a)return!0
if(!1===a)return!1
throw A.am(A.b8(a,"bool"),new Error())},
yQ(a){if(!0===a)return!0
if(!1===a)return!1
if(a==null)return a
throw A.am(A.b8(a,"bool?"),new Error())},
ro(a){if(typeof a=="number")return a
throw A.am(A.b8(a,"double"),new Error())},
yR(a){if(typeof a=="number")return a
if(a==null)return a
throw A.am(A.b8(a,"double?"),new Error())},
b9(a){return typeof a=="number"&&Math.floor(a)===a},
H(a){if(typeof a=="number"&&Math.floor(a)===a)return a
throw A.am(A.b8(a,"int"),new Error())},
uJ(a){if(typeof a=="number"&&Math.floor(a)===a)return a
if(a==null)return a
throw A.am(A.b8(a,"int?"),new Error())},
zu(a){return typeof a=="number"},
a1(a){if(typeof a=="number")return a
throw A.am(A.b8(a,"num"),new Error())},
ir(a){if(typeof a=="number")return a
if(a==null)return a
throw A.am(A.b8(a,"num?"),new Error())},
zx(a){return typeof a=="string"},
af(a){if(typeof a=="string")return a
throw A.am(A.b8(a,"String"),new Error())},
dA(a){if(typeof a=="string")return a
if(a==null)return a
throw A.am(A.b8(a,"String?"),new Error())},
uK(a){if(A.uY(a))return a
throw A.am(A.b8(a,"JSObject"),new Error())},
rp(a){if(a==null)return a
if(A.uY(a))return a
throw A.am(A.b8(a,"JSObject?"),new Error())},
v7(a,b){var s,r,q
for(s="",r="",q=0;q<a.length;++q,r=", ")s+=r+A.b0(a[q],b)
return s},
zU(a,b){var s,r,q,p,o,n,m=a.x,l=a.y
if(""===m)return"("+A.v7(l,b)+")"
s=l.length
r=m.split(",")
q=r.length-s
for(p="(",o="",n=0;n<s;++n,o=", "){p+=o
if(q===0)p+="{"
p+=A.b0(l[n],b)
if(q>=0)p+=" "+r[q];++q}return p+"})"},
uV(a3,a4,a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1=", ",a2=null
if(a5!=null){s=a5.length
if(a4==null)a4=A.b([],t.s)
else a2=a4.length
r=a4.length
for(q=s;q>0;--q)a4.push("T"+(r+q))
for(p=t.X,o="<",n="",q=0;q<s;++q,n=a1){m=a4.length
l=m-1-q
if(!(l>=0))return A.a(a4,l)
o=o+n+a4[l]
k=a5[q]
j=k.w
if(!(j===2||j===3||j===4||j===5||k===p))o+=" extends "+A.b0(k,a4)}o+=">"}else o=""
p=a3.x
i=a3.y
h=i.a
g=h.length
f=i.b
e=f.length
d=i.c
c=d.length
b=A.b0(p,a4)
for(a="",a0="",q=0;q<g;++q,a0=a1)a+=a0+A.b0(h[q],a4)
if(e>0){a+=a0+"["
for(a0="",q=0;q<e;++q,a0=a1)a+=a0+A.b0(f[q],a4)
a+="]"}if(c>0){a+=a0+"{"
for(a0="",q=0;q<c;q+=3,a0=a1){a+=a0
if(d[q+1])a+="required "
a+=A.b0(d[q+2],a4)+" "+d[q]}a+="}"}if(a2!=null){a4.toString
a4.length=a2}return o+"("+a+") => "+b},
b0(a,b){var s,r,q,p,o,n,m,l=a.w
if(l===5)return"erased"
if(l===2)return"dynamic"
if(l===3)return"void"
if(l===1)return"Never"
if(l===4)return"any"
if(l===6){s=a.x
r=A.b0(s,b)
q=s.w
return(q===11||q===12?"("+r+")":r)+"?"}if(l===7)return"FutureOr<"+A.b0(a.x,b)+">"
if(l===8){p=A.Ac(a.x)
o=a.y
return o.length>0?p+("<"+A.v7(o,b)+">"):p}if(l===10)return A.zU(a,b)
if(l===11)return A.uV(a,b,null)
if(l===12)return A.uV(a.x,b,a.y)
if(l===13){n=a.x
m=b.length
n=m-1-n
if(!(n>=0&&n<m))return A.a(b,n)
return b[n]}return"?"},
Ac(a){var s=A.vL(a)
if(s!=null)return s
return"minified:"+a},
yK(a,b){var s=a.tR[b]
while(typeof s=="string")s=a.tR[s]
return s},
yJ(a,b){var s,r,q,p,o,n=a.eT,m=n[b]
if(m==null)return A.nF(a,b,!1)
else if(typeof m=="number"){s=m
r=A.f0(a,5,"#")
q=A.nK(s)
for(p=0;p<s;++p)q[p]=r
o=A.f_(a,b,q)
n[b]=o
return o}else return m},
yI(a,b){return A.uH(a.tR,b)},
yH(a,b){return A.uH(a.eT,b)},
nF(a,b,c){var s,r=a.eC,q=r.get(b)
if(q!=null)return q
s=A.uE(a,null,b,!1)
r.set(b,s)
return s},
f1(a,b,c){var s,r,q=b.z
if(q==null)q=b.z=new Map()
s=q.get(c)
if(s!=null)return s
r=A.uE(a,b,c,!0)
q.set(c,r)
return r},
uF(a,b,c){var s,r,q,p=b.Q
if(p==null)p=b.Q=new Map()
s=c.as
r=p.get(s)
if(r!=null)return r
q=A.rl(a,b,c.w===9?c.y:[c])
p.set(s,q)
return q},
uE(a,b,c,d){return A.yw(A.yq(a,b,c,d))},
cq(a,b){b.a=A.zj
b.b=A.zk
return b},
f0(a,b,c){var s,r,q=a.eC.get(c)
if(q!=null)return q
s=new A.bg(null,null)
s.w=b
s.as=c
r=A.cq(a,s)
a.eC.set(c,r)
return r},
uC(a,b,c){var s,r=b.as+"?",q=a.eC.get(r)
if(q!=null)return q
s=A.yF(a,b,r,c)
a.eC.set(r,s)
return s},
yF(a,b,c,d){var s,r,q
if(d){s=b.w
r=!0
if(!A.d2(b))if(!(b===t.P||b===t.T))if(s!==6)r=s===7&&A.dF(b.x)
if(r)return b
else if(s===1)return t.P}q=new A.bg(null,null)
q.w=6
q.x=b
q.as=c
return A.cq(a,q)},
uB(a,b,c){var s,r=b.as+"/",q=a.eC.get(r)
if(q!=null)return q
s=A.yD(a,b,r,c)
a.eC.set(r,s)
return s},
yD(a,b,c,d){var s,r
if(d){s=b.w
if(A.d2(b)||b===t.K)return b
else if(s===1)return A.f_(a,"a_",[b])
else if(b===t.P||b===t.T)return t.gK}r=new A.bg(null,null)
r.w=7
r.x=b
r.as=c
return A.cq(a,r)},
yG(a,b){var s,r,q=""+b+"^",p=a.eC.get(q)
if(p!=null)return p
s=new A.bg(null,null)
s.w=13
s.x=b
s.as=q
r=A.cq(a,s)
a.eC.set(q,r)
return r},
eZ(a){var s,r,q,p=a.length
for(s="",r="",q=0;q<p;++q,r=",")s+=r+a[q].as
return s},
yC(a){var s,r,q,p,o,n=a.length
for(s="",r="",q=0;q<n;q+=3,r=","){p=a[q]
o=a[q+1]?"!":":"
s+=r+p+o+a[q+2].as}return s},
f_(a,b,c){var s,r,q,p=b
if(c.length>0)p+="<"+A.eZ(c)+">"
s=a.eC.get(p)
if(s!=null)return s
r=new A.bg(null,null)
r.w=8
r.x=b
r.y=c
if(c.length>0)r.c=c[0]
r.as=p
q=A.cq(a,r)
a.eC.set(p,q)
return q},
rl(a,b,c){var s,r,q,p,o,n
if(b.w===9){s=b.x
r=b.y.concat(c)}else{r=c
s=b}q=s.as+(";<"+A.eZ(r)+">")
p=a.eC.get(q)
if(p!=null)return p
o=new A.bg(null,null)
o.w=9
o.x=s
o.y=r
o.as=q
n=A.cq(a,o)
a.eC.set(q,n)
return n},
uD(a,b,c){var s,r,q="+"+(b+"("+A.eZ(c)+")"),p=a.eC.get(q)
if(p!=null)return p
s=new A.bg(null,null)
s.w=10
s.x=b
s.y=c
s.as=q
r=A.cq(a,s)
a.eC.set(q,r)
return r},
uA(a,b,c){var s,r,q,p,o,n=b.as,m=c.a,l=m.length,k=c.b,j=k.length,i=c.c,h=i.length,g="("+A.eZ(m)
if(j>0){s=l>0?",":""
g+=s+"["+A.eZ(k)+"]"}if(h>0){s=l>0?",":""
g+=s+"{"+A.yC(i)+"}"}r=n+(g+")")
q=a.eC.get(r)
if(q!=null)return q
p=new A.bg(null,null)
p.w=11
p.x=b
p.y=c
p.as=r
o=A.cq(a,p)
a.eC.set(r,o)
return o},
rm(a,b,c,d){var s,r=b.as+("<"+A.eZ(c)+">"),q=a.eC.get(r)
if(q!=null)return q
s=A.yE(a,b,c,r,d)
a.eC.set(r,s)
return s},
yE(a,b,c,d,e){var s,r,q,p,o,n,m,l
if(e){s=c.length
r=A.nK(s)
for(q=0,p=0;p<s;++p){o=c[p]
if(o.w===1){r[p]=o;++q}}if(q>0){n=A.d1(a,b,r,0)
m=A.dC(a,c,r,0)
return A.rm(a,n,m,c!==m)}}l=new A.bg(null,null)
l.w=12
l.x=b
l.y=c
l.as=d
return A.cq(a,l)},
yq(a,b,c,d){return{u:a,e:b,r:c,s:[],p:0,n:d}},
yw(a){var s,r,q,p,o,n,m,l=a.r,k=a.s
for(s=l.length,r=0;r<s;){q=l.charCodeAt(r)
if(q>=48&&q<=57)r=A.ys(r+1,q,l,k)
else if((((q|32)>>>0)-97&65535)<26||q===95||q===36||q===124)r=A.ut(a,r,l,k,!1)
else if(q===46)r=A.ut(a,r,l,k,!0)
else{++r
switch(q){case 44:break
case 58:k.push(!1)
break
case 33:k.push(!0)
break
case 59:k.push(A.cZ(a.u,a.e,k.pop()))
break
case 94:k.push(A.yG(a.u,k.pop()))
break
case 35:k.push(A.f0(a.u,5,"#"))
break
case 64:k.push(A.f0(a.u,2,"@"))
break
case 126:k.push(A.f0(a.u,3,"~"))
break
case 60:k.push(a.p)
a.p=k.length
break
case 62:A.yu(a,k)
break
case 38:A.yt(a,k)
break
case 63:p=a.u
k.push(A.uC(p,A.cZ(p,a.e,k.pop()),a.n))
break
case 47:p=a.u
k.push(A.uB(p,A.cZ(p,a.e,k.pop()),a.n))
break
case 40:k.push(-3)
k.push(a.p)
a.p=k.length
break
case 41:A.yr(a,k)
break
case 91:k.push(a.p)
a.p=k.length
break
case 93:o=k.splice(a.p)
A.uu(a.u,a.e,o)
a.p=k.pop()
k.push(o)
k.push(-1)
break
case 123:k.push(a.p)
a.p=k.length
break
case 125:o=k.splice(a.p)
A.yx(a.u,a.e,o)
a.p=k.pop()
k.push(o)
k.push(-2)
break
case 43:n=l.indexOf("(",r)
k.push(l.substring(r,n))
k.push(-4)
k.push(a.p)
a.p=k.length
r=n+1
break
default:throw"Bad character "+q}}}m=k.pop()
return A.cZ(a.u,a.e,m)},
ys(a,b,c,d){var s,r,q=b-48
for(s=c.length;a<s;++a){r=c.charCodeAt(a)
if(!(r>=48&&r<=57))break
q=q*10+(r-48)}d.push(q)
return a},
ut(a,b,c,d,e){var s,r,q,p,o,n,m=b+1
for(s=c.length;m<s;++m){r=c.charCodeAt(m)
if(r===46){if(e)break
e=!0}else{if(!((((r|32)>>>0)-97&65535)<26||r===95||r===36||r===124))q=r>=48&&r<=57
else q=!0
if(!q)break}}p=c.substring(b,m)
if(e){s=a.u
o=a.e
if(o.w===9)o=o.x
n=A.yK(s,o.x)[p]
if(n==null)A.Z('No "'+p+'" in "'+A.xZ(o)+'"')
d.push(A.f1(s,o,n))}else d.push(p)
return m},
yu(a,b){var s,r=a.u,q=A.us(a,b),p=b.pop()
if(typeof p=="string")b.push(A.f_(r,p,q))
else{s=A.cZ(r,a.e,p)
switch(s.w){case 11:b.push(A.rm(r,s,q,a.n))
break
default:b.push(A.rl(r,s,q))
break}}},
yr(a,b){var s,r,q,p=a.u,o=b.pop(),n=null,m=null
if(typeof o=="number")switch(o){case-1:n=b.pop()
break
case-2:m=b.pop()
break
default:b.push(o)
break}else b.push(o)
s=A.us(a,b)
o=b.pop()
switch(o){case-3:o=b.pop()
if(n==null)n=p.sEA
if(m==null)m=p.sEA
r=A.cZ(p,a.e,o)
q=new A.hU()
q.a=s
q.b=n
q.c=m
b.push(A.uA(p,r,q))
return
case-4:b.push(A.uD(p,b.pop(),s))
return
default:throw A.h(A.fn("Unexpected state under `()`: "+A.r(o)))}},
yt(a,b){var s=b.pop()
if(0===s){b.push(A.f0(a.u,1,"0&"))
return}if(1===s){b.push(A.f0(a.u,4,"1&"))
return}throw A.h(A.fn("Unexpected extended operation "+A.r(s)))},
us(a,b){var s=b.splice(a.p)
A.uu(a.u,a.e,s)
a.p=b.pop()
return s},
cZ(a,b,c){if(typeof c=="string")return A.f_(a,c,a.sEA)
else if(typeof c=="number"){b.toString
return A.yv(a,b,c)}else return c},
uu(a,b,c){var s,r=c.length
for(s=0;s<r;++s)c[s]=A.cZ(a,b,c[s])},
yx(a,b,c){var s,r=c.length
for(s=2;s<r;s+=3)c[s]=A.cZ(a,b,c[s])},
yv(a,b,c){var s,r,q=b.w
if(q===9){if(c===0)return b.x
s=b.y
r=s.length
if(c<=r)return s[c-1]
c-=r
b=b.x
q=b.w}else if(c===0)return b
if(q!==8)throw A.h(A.fn("Indexed base must be an interface type"))
s=b.y
if(c<=s.length)return s[c-1]
throw A.h(A.fn("Bad index "+c+" for "+b.p(0)))},
B7(a,b,c){var s,r=b.d
if(r==null)r=b.d=new Map()
s=r.get(c)
if(s==null){s=A.at(a,b,null,c,null)
r.set(c,s)}return s},
at(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i
if(b===d)return!0
if(A.d2(d))return!0
s=b.w
if(s===4)return!0
if(A.d2(b))return!1
if(b.w===1)return!0
r=s===13
if(r)if(A.at(a,c[b.x],c,d,e))return!0
q=d.w
p=t.P
if(b===p||b===t.T){if(q===7)return A.at(a,b,c,d.x,e)
return d===p||d===t.T||q===6}if(d===t.K){if(s===7)return A.at(a,b.x,c,d,e)
return s!==6}if(s===7){if(!A.at(a,b.x,c,d,e))return!1
return A.at(a,A.r9(a,b),c,d,e)}if(s===6)return A.at(a,p,c,d,e)&&A.at(a,b.x,c,d,e)
if(q===7){if(A.at(a,b,c,d.x,e))return!0
return A.at(a,b,c,A.r9(a,d),e)}if(q===6)return A.at(a,b,c,p,e)||A.at(a,b,c,d.x,e)
if(r)return!1
p=s!==11
if((!p||s===12)&&d===t.gY)return!0
o=s===10
if(o&&d===t.lZ)return!0
if(q===12){if(b===t.et)return!0
if(s!==12)return!1
n=b.y
m=d.y
l=n.length
if(l!==m.length)return!1
c=c==null?n:n.concat(c)
e=e==null?m:m.concat(e)
for(k=0;k<l;++k){j=n[k]
i=m[k]
if(!A.at(a,j,c,i,e)||!A.at(a,i,e,j,c))return!1}return A.uX(a,b.x,c,d.x,e)}if(q===11){if(b===t.et)return!0
if(p)return!1
return A.uX(a,b,c,d,e)}if(s===8){if(q!==8)return!1
return A.zr(a,b,c,d,e)}if(o&&q===10)return A.zw(a,b,c,d,e)
return!1},
uX(a3,a4,a5,a6,a7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2
if(!A.at(a3,a4.x,a5,a6.x,a7))return!1
s=a4.y
r=a6.y
q=s.a
p=r.a
o=q.length
n=p.length
if(o>n)return!1
m=n-o
l=s.b
k=r.b
j=l.length
i=k.length
if(o+j<n+i)return!1
for(h=0;h<o;++h){g=q[h]
if(!A.at(a3,p[h],a7,g,a5))return!1}for(h=0;h<m;++h){g=l[h]
if(!A.at(a3,p[o+h],a7,g,a5))return!1}for(h=0;h<i;++h){g=l[m+h]
if(!A.at(a3,k[h],a7,g,a5))return!1}f=s.c
e=r.c
d=f.length
c=e.length
for(b=0,a=0;a<c;a+=3){a0=e[a]
for(;;){if(b>=d)return!1
a1=f[b]
b+=3
if(a0<a1)return!1
a2=f[b-2]
if(a1<a0){if(a2)return!1
continue}g=e[a+1]
if(a2&&!g)return!1
g=f[b-1]
if(!A.at(a3,e[a+2],a7,g,a5))return!1
break}}while(b<d){if(f[b+1])return!1
b+=3}return!0},
zr(a,b,c,d,e){var s,r,q,p,o,n=b.x,m=d.x
while(n!==m){s=a.tR[n]
if(s==null)return!1
if(typeof s=="string"){n=s
continue}r=s[m]
if(r==null)return!1
q=r.length
p=q>0?new Array(q):v.typeUniverse.sEA
for(o=0;o<q;++o)p[o]=A.f1(a,b,r[o])
return A.uI(a,p,null,c,d.y,e)}return A.uI(a,b.y,null,c,d.y,e)},
uI(a,b,c,d,e,f){var s,r=b.length
for(s=0;s<r;++s)if(!A.at(a,b[s],d,e[s],f))return!1
return!0},
zw(a,b,c,d,e){var s,r=b.y,q=d.y,p=r.length
if(p!==q.length)return!1
if(b.x!==d.x)return!1
for(s=0;s<p;++s)if(!A.at(a,r[s],c,q[s],e))return!1
return!0},
dF(a){var s=a.w,r=!0
if(!(a===t.P||a===t.T))if(!A.d2(a))if(s!==6)r=s===7&&A.dF(a.x)
return r},
d2(a){var s=a.w
return s===2||s===3||s===4||s===5||a===t.X},
uH(a,b){var s,r,q=Object.keys(b),p=q.length
for(s=0;s<p;++s){r=q[s]
a[r]=b[r]}},
nK(a){return a>0?new Array(a):v.typeUniverse.sEA},
bg:function bg(a,b){var _=this
_.a=a
_.b=b
_.r=_.f=_.d=_.c=null
_.w=0
_.as=_.Q=_.z=_.y=_.x=null},
hU:function hU(){this.c=this.b=this.a=null},
ip:function ip(a){this.a=a},
hQ:function hQ(){},
eY:function eY(a){this.a=a},
yb(){var s,r,q
if(self.scheduleImmediate!=null)return A.Aj()
if(self.MutationObserver!=null&&self.document!=null){s={}
r=self.document.createElement("div")
q=self.document.createElement("span")
s.a=null
new self.MutationObserver(A.dE(new A.ms(s),1)).observe(r,{childList:true})
return new A.mr(s,r,q)}else if(self.setImmediate!=null)return A.Ak()
return A.Al()},
yc(a){self.scheduleImmediate(A.dE(new A.mt(a),0))},
yd(a){self.setImmediate(A.dE(new A.mu(a),0))},
ye(a){A.ug(B.aJ,a)},
ug(a,b){var s=B.a.u(a.a,1000)
return A.yB(s<0?0:s,b)},
yB(a,b){var s=new A.nD()
s.hr(a,b)
return s},
O(a){return new A.ev(new A.A($.E,a.j("A<0>")),a.j("ev<0>"))},
M(a,b){a.$2(0,null)
b.b=!0
return b.a},
B(a,b){A.yU(a,b)},
L(a,b){b.aK(a)},
K(a,b){b.ck(A.aq(a),A.bj(a))},
yU(a,b){var s,r,q=new A.nM(b),p=new A.nN(b)
if(a instanceof A.A)a.f7(q,p,t.z)
else{s=t.z
if(a instanceof A.A)a.aB(q,p,s)
else{r=new A.A($.E,t.j_)
r.a=8
r.c=a
r.f7(q,p,s)}}},
P(a){var s=function(b,c){return function(d,e){while(true){try{b(d,e)
break}catch(q){e=q
d=c}}}}(a,1),r=$.E
return r.c4(r,new A.oD(s))},
uy(a,b,c){return 0},
fo(a){var s
if(t.R.b(a)){s=a.gbk()
if(s!=null)return s}return B.a3},
tq(a,b){var s
b.a(a)
s=new A.A($.E,b.j("A<0>"))
s.b2(a)
return s},
tp(a,b){var s
if(!b.b(null))throw A.h(A.iR(null,"computation","The type parameter is not nullable"))
s=new A.A($.E,b.j("A<0>"))
A.hx(a,new A.jm(null,s,b))
return s},
wZ(a,b){var s,r,q=new A.A($.E,b.j("A<0>")),p=new A.eX(q,b.j("eX<0>")),o=new A.jo(p,b),n=new A.jn(p)
for(s=t.H,r=0;r<2;++r)a[r].aB(o,n,s)
return q},
wY(a,b,c,d){var s=new A.jl(d,null,b,c),r=$.E,q=new A.A(r,c.j("A<0>"))
if(r!==B.j)s=r.c4(r,s)
a.b1(new A.b6(q,2,null,s,a.$ti.j("@<1>").X(c).j("b6<1,2>")))
return q},
y8(a,b){return new A.es(a,b)},
uW(a,b){var s=$.E
if(s===B.j)return null
s.i3(s,a,b)
return null},
zm(a,b){if($.E!==B.j)A.uW(a,b)
if(b==null)if(t.R.b(a)){b=a.gbk()
if(b==null){A.u2(a,B.a3)
b=B.a3}}else b=B.a3
else if(t.R.b(a))A.u2(a,b)
return new A.au(a,b)},
yl(a,b,c){var s=new A.A(b,c.j("A<0>"))
s.a=8
s.c=a
return s},
rg(a,b){var s=new A.A($.E,b.j("A<0>"))
s.a=8
s.c=a
return s},
mJ(a,b,c){var s,r,q,p,o={},n=o.a=a
while(s=n.a,(s&4)!==0){n=n.c
o.a=n}if(n===b){s=A.ua()
b.bm(new A.au(new A.be(!0,n,null,"Cannot complete a future with itself"),s))
return}r=b.a&1
s=n.a=s|r
if((s&24)===0){q=b.c
b.a=b.a&1|4
b.c=n
n.eR(q)
return}if(!c)if(b.c==null)n=(s&16)===0||r!==0
else n=!1
else n=!0
if(n){q=b.br()
b.bT(o.a)
A.cV(b,q)
return}b.a^=2
p=b.b
p.bv(p,new A.mK(o,b))},
cV(a,b){var s,r,q,p,o,n,m,l,k,j,i,h={},g=h.a=a
for(;;){s={}
r=g.a
q=(r&16)===0
p=!q
if(b==null){if(p&&(r&1)===0){r=g.c
g=g.b
g.bp(g,r.a,r.b)}return}s.a=b
o=b.a
for(g=b;o!=null;g=o,o=n){g.a=null
A.cV(h.a,g)
s.a=o
n=o.a}m=h.a.c
s.b=p
s.c=m
if(q){r=g.c
r=(r&1)!==0||(r&15)===8}else r=!0
if(r){l=g.b.b
k=$.E
if(k!==l)$.E=l
else k=null
g=g.c
if((g&15)===8)new A.mO(s,h,p).$0()
else if(q){if((g&1)!==0)new A.mN(s,m).$0()}else if((g&2)!==0)new A.mM(h,s).$0()
if(k!=null)$.E=k
g=s.c
if(g instanceof A.A){r=s.a.$ti
r=r.j("a_<2>").b(g)||!r.y[1].b(g)}else r=!1
if(r){j=s.a.b
if((g.a&24)!==0){i=j.c
j.c=null
b=j.c6(i)
j.a=g.a&30|j.a&1
j.c=g.c
h.a=g
continue}else A.mJ(g,j,!0)
return}}j=s.a.b
i=j.c
j.c=null
b=j.c6(i)
g=s.b
r=s.c
if(!g){j.a=8
j.c=r}else{j.a=j.a&1|16
j.c=r}h.a=j
g=j}},
v5(a,b){if(t.ng.b(a))return b.c4(b,a)
if(t.mq.b(a))return b.c5(b,a)
throw A.h(A.iR(a,"onError",u.c))},
zG(){var s,r
for(s=$.dB;s!=null;s=$.dB){$.f7=null
r=s.b
$.dB=r
if(r==null)$.f6=null
s.a.$0()}},
A6(){$.rs=!0
try{A.zG()}finally{$.f7=null
$.rs=!1
if($.dB!=null)$.rY().$1(A.vg())}},
v8(a){var s=new A.hK(a),r=$.f6
if(r==null){$.dB=$.f6=s
if(!$.rs)$.rY().$1(A.vg())}else $.f6=r.b=s},
A_(a){var s,r,q,p=$.dB
if(p==null){A.v8(a)
$.f7=$.f6
return}s=new A.hK(a)
r=$.f7
if(r==null){s.b=p
$.dB=$.f7=s}else{q=r.b
s.b=q
$.f7=r.b=s
if(q==null)$.f6=s}},
BC(a){var s=$.E
if(B.j===s){A.rC(B.j,a)
return}A.rC(s,s.b8(s,a))
return},
C9(a){return new A.cp(A.bB(a,"stream",t.K))},
ub(a){var s=null
return new A.dt(s,s,s,s,a.j("dt<0>"))},
rD(a){return},
uk(a,b){return a.c5(a,b==null?A.Am():b)},
yf(a,b){if(b==null)b=A.Ao()
if(t.b9.b(b))return a.c4(a,b)
if(t.i6.b(b))return a.c5(a,b)
throw A.h(A.aG("handleError callback must take either an Object (the error), or both an Object (the error) and a StackTrace.",null))},
zJ(a){},
zL(a,b){var s=$.E
s.bp(s,a,b)},
zK(){},
zX(a,b,c){var s,r,q,p
try{b.$1(a.$0())}catch(p){s=A.aq(p)
r=A.bj(p)
q=A.uW(s,r)
if(q!=null)c.$2(q.a,q.b)
else c.$2(s,r)}},
z_(a,b,c){var s=a.ae()
if(s!==$.fg())s.bi(new A.nV(b,c))
else b.ac(c)},
z0(a,b){return new A.nU(a,b)},
hx(a,b){var s=$.E
if(s===B.j)return s.eg(s,a,b)
return s.eg(s,a,s.jS(b))},
zW(a,b){A.A_(new A.or(a,b))},
rC(a,b){if(B.j!==a)b=a.fo(b,t.H)
A.v8(b)},
ms:function ms(a){this.a=a},
mr:function mr(a,b,c){this.a=a
this.b=b
this.c=c},
mt:function mt(a){this.a=a},
mu:function mu(a){this.a=a},
nD:function nD(){this.b=null},
nE:function nE(a,b){this.a=a
this.b=b},
ev:function ev(a,b){this.a=a
this.b=!1
this.$ti=b},
nM:function nM(a){this.a=a},
nN:function nN(a){this.a=a},
oD:function oD(a){this.a=a},
dz:function dz(a){var _=this
_.a=a
_.e=_.d=_.c=_.b=null},
b7:function b7(a,b){this.a=a
this.$ti=b},
au:function au(a,b){this.a=a
this.b=b},
jm:function jm(a,b,c){this.a=a
this.b=b
this.c=c},
jo:function jo(a,b){this.a=a
this.b=b},
jn:function jn(a){this.a=a},
jl:function jl(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
es:function es(a,b){this.a=a
this.b=b},
dv:function dv(){},
b4:function b4(a,b){this.a=a
this.$ti=b},
eX:function eX(a,b){this.a=a
this.$ti=b},
b6:function b6(a,b,c,d,e){var _=this
_.a=null
_.b=a
_.c=b
_.d=c
_.e=d
_.$ti=e},
A:function A(a,b){var _=this
_.a=0
_.b=a
_.c=null
_.$ti=b},
mG:function mG(a,b){this.a=a
this.b=b},
mL:function mL(a,b){this.a=a
this.b=b},
mK:function mK(a,b){this.a=a
this.b=b},
mI:function mI(a,b){this.a=a
this.b=b},
mH:function mH(a,b){this.a=a
this.b=b},
mO:function mO(a,b,c){this.a=a
this.b=b
this.c=c},
mP:function mP(a,b){this.a=a
this.b=b},
mQ:function mQ(a){this.a=a},
mN:function mN(a,b){this.a=a
this.b=b},
mM:function mM(a,b){this.a=a
this.b=b},
mR:function mR(a,b){this.a=a
this.b=b},
mS:function mS(a,b,c){this.a=a
this.b=b
this.c=c},
mT:function mT(a,b,c){this.a=a
this.b=b
this.c=c},
mU:function mU(a,b){this.a=a
this.b=b},
hK:function hK(a){this.a=a
this.b=null},
cO:function cO(){},
lh:function lh(a){this.a=a},
li:function li(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
lf:function lf(a,b){this.a=a
this.b=b},
lg:function lg(){},
lj:function lj(a,b){this.a=a
this.b=b},
lk:function lk(a,b){this.a=a
this.b=b},
ij:function ij(){},
ny:function ny(a){this.a=a},
nx:function nx(a){this.a=a},
hL:function hL(){},
dt:function dt(a,b,c,d,e){var _=this
_.a=null
_.b=0
_.c=null
_.d=a
_.e=b
_.f=c
_.r=d
_.$ti=e},
b5:function b5(a,b){this.a=a
this.$ti=b},
ez:function ez(a,b,c,d,e){var _=this
_.w=a
_.a=b
_.c=c
_.d=d
_.e=e
_.r=_.f=null},
ew:function ew(){},
mv:function mv(a){this.a=a},
eW:function eW(){},
hN:function hN(){},
cU:function cU(a){this.b=a
this.a=null},
mD:function mD(){},
eL:function eL(){this.a=0
this.c=this.b=null},
n9:function n9(a,b){this.a=a
this.b=b},
cp:function cp(a){this.a=null
this.b=a
this.c=!1},
nV:function nV(a,b){this.a=a
this.b=b},
nU:function nU(a,b){this.a=a
this.b=b},
mo:function mo(){},
mq:function mq(a,b,c){this.a=a
this.b=b
this.c=c},
mp:function mp(a,b){this.a=a
this.b=b},
or:function or(a,b){this.a=a
this.b=b},
up(a,b){var s=a[b]
return s===a?null:s},
ri(a,b,c){if(c==null)a[b]=a
else a[b]=c},
rh(){var s=Object.create(null)
A.ri(s,"<non-identifier-key>",s)
delete s["<non-identifier-key>"]
return s},
k8(a,b){return new A.b2(a.j("@<0>").X(b).j("b2<1,2>"))},
h4(a,b,c){return A.vp(a,new A.b2(b.j("@<0>").X(c).j("b2<1,2>")))},
u(a,b){return new A.b2(a.j("@<0>").X(b).j("b2<1,2>"))},
tQ(a){return new A.cY(a.j("cY<0>"))},
aN(a){return new A.cY(a.j("cY<0>"))},
rj(){var s=Object.create(null)
s["<non-identifier-key>"]=s
delete s["<non-identifier-key>"]
return s},
r_(a,b){var s
A.aj(b,"index")
if(t.O.b(a)){if(b>=a.length)return null
return J.dI(a,b)}s=J.D(a)
do if(!s.k())return null
while(--b,b>=0)
return s.gl()},
r4(a,b,c){var s=A.k8(b,c)
s.v(0,a)
return s},
xi(a,b){var s,r,q=A.tQ(b)
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.i)(a),++r)q.A(0,b.a(a[r]))
return q},
r5(a){var s,r
if(A.rQ(a))return"{...}"
s=new A.bx("")
try{r={}
$.b1.push(a)
s.a+="{"
r.a=!0
a.Y(0,new A.kp(r,s))
s.a+="}"}finally{if(0>=$.b1.length)return A.a($.b1,-1)
$.b1.pop()}r=s.a
return r.charCodeAt(0)==0?r:r},
xk(a,b,c){var s,r,q=A.a2(b),p=new J.bl(b,b.length,q.j("bl<1>")),o=A.a2(c),n=new J.bl(c,c.length,o.j("bl<1>")),m=p.k(),l=n.k()
q=q.c
o=o.c
for(;;){if(!(m&&l))break
s=p.d
if(s==null)s=q.a(s)
r=n.d
a.m(0,s,r==null?o.a(r):r)
m=p.k()
l=n.k()}if(m||l)throw A.h(A.aG("Iterables do not have same length.",null))},
eC:function eC(){},
mV:function mV(a){this.a=a},
eD:function eD(a){var _=this
_.a=0
_.e=_.d=_.c=_.b=null
_.$ti=a},
cW:function cW(a,b){this.a=a
this.$ti=b},
hV:function hV(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
cY:function cY(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
n3:function n3(a){this.a=a
this.c=this.b=null},
i_:function i_(a,b,c){var _=this
_.a=a
_.b=b
_.d=_.c=null
_.$ti=c},
y:function y(){},
I:function I(){},
ko:function ko(a){this.a=a},
kp:function kp(a,b){this.a=a
this.b=b},
eF:function eF(a,b){this.a=a
this.$ti=b},
i0:function i0(a,b,c){var _=this
_.a=a
_.b=b
_.c=null
_.$ti=c},
bQ:function bQ(){},
eS:function eS(){},
zO(a,b){var s,r,q,p=null
try{p=JSON.parse(a)}catch(r){s=A.aq(r)
q=A.bH(String(s),null,null)
throw A.h(q)}q=A.o1(p)
return q},
o1(a){var s
if(a==null)return null
if(typeof a!="object")return a
if(!Array.isArray(a))return new A.hX(a,Object.create(null))
for(s=0;s<a.length;++s)a[s]=A.o1(a[s])
return a},
yN(a,b,c){var s,r,q,p,o,n=c-b
if(n<=4096)s=$.w3()
else s=new Uint8Array(n)
for(r=a.length,q=0;q<n;++q){p=b+q
if(!(p<r))return A.a(a,p)
o=a[p]
if((o&255)!==o)o=255
s[q]=o}return s},
yM(a,b,c,d){var s=a?$.w2():$.w1()
if(s==null)return null
if(0===c&&d===b.length)return A.uG(s,b)
return A.uG(s,b.subarray(c,d))},
uG(a,b){var s,r
try{s=a.decode(b)
return s}catch(r){}return null},
tL(a,b,c){return new A.dh(a,b)},
z6(a){return a.lo()},
ym(a,b){return new A.n0(a,[],A.Aw())},
yn(a,b,c){var s,r=new A.bx(""),q=A.ym(r,b)
q.cw(a)
s=r.a
return s.charCodeAt(0)==0?s:s},
yO(a){switch(a){case 65:return"Missing extension byte"
case 67:return"Unexpected extension byte"
case 69:return"Invalid UTF-8 byte"
case 71:return"Overlong encoding"
case 73:return"Out of unicode range"
case 75:return"Encoded surrogate"
case 77:return"Unfinished UTF-8 octet sequence"
default:return""}},
hX:function hX(a,b){this.a=a
this.b=b
this.c=null},
n_:function n_(a){this.a=a},
hY:function hY(a){this.a=a},
nI:function nI(){},
nH:function nH(){},
fz:function fz(){},
fC:function fC(){},
j4:function j4(){},
dh:function dh(a,b){this.a=a
this.b=b},
h0:function h0(a,b){this.a=a
this.b=b},
jZ:function jZ(){},
k0:function k0(a){this.b=a},
k_:function k_(a){this.a=a},
n1:function n1(){},
n2:function n2(a,b){this.a=a
this.b=b},
n0:function n0(a,b,c){this.c=a
this.a=b
this.b=c},
m8:function m8(){},
m9:function m9(){},
nJ:function nJ(a){this.b=0
this.c=a},
hE:function hE(a){this.a=a},
f2:function f2(a){this.a=a
this.b=16
this.c=0},
wS(a,b){a=A.am(a,new Error())
a.stack=b.p(0)
throw a},
aa(a,b,c,d){var s,r=c?J.r1(a,d):J.tG(a,d)
if(a!==0&&b!=null)for(s=0;s<r.length;++s)r[s]=b
return r},
xj(a,b,c){var s,r,q=A.b([],c.j("n<0>"))
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.i)(a),++r)q.push(a[r])
q.$flags=1
return q},
T(a,b){var s,r
if(Array.isArray(a))return A.b(a.slice(0),b.j("n<0>"))
s=A.b([],b.j("n<0>"))
for(r=J.D(a);r.k();)s.push(r.gl())
return s},
tR(a,b,c){var s,r,q=J.r1(a,c)
for(s=0;s<a;++s){r=b.$1(s)
if(!(s<q.length))return A.a(q,s)
q[s]=r}return q},
aQ(a,b,c){var s,r,q,p,o
A.aj(b,"start")
s=c==null
r=!s
if(r){q=c-b
if(q<0)throw A.h(A.ag(c,b,null,"end",null))
if(q===0)return""}if(Array.isArray(a)){p=a
o=p.length
if(s)c=o
return A.u1(b>0||c<o?p.slice(b,c):p)}if(t.ho.b(a))return A.y2(a,b,c)
if(r)a=J.fj(a,c)
if(b>0)a=J.ct(a,b)
s=A.T(a,t.S)
return A.u1(s)},
y2(a,b,c){var s=a.length
if(b>=s)return""
return A.xV(a,b,c==null||c>s?s:c)},
cg(a,b){return new A.e5(a,A.tK(a,!1,!0,b,!1,""))},
rb(a,b,c){var s=J.D(b)
if(!s.k())return a
if(c.length===0){do a+=A.r(s.gl())
while(s.k())}else{a+=A.r(s.gl())
while(s.k())a=a+c+A.r(s.gl())}return a},
yL(a,b,c,d){var s,r,q,p,o,n="0123456789ABCDEF"
if(c===B.G){s=$.w0()
s=s.b.test(b)}else s=!1
if(s)return b
r=B.bg.dr(b)
for(s=r.length,q=0,p="";q<s;++q){o=r[q]
if(o<128&&("\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\u03f6\x00\u0404\u03f4 \u03f4\u03f6\u01f6\u01f6\u03f6\u03fc\u01f4\u03ff\u03ff\u0584\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u05d4\u01f4\x00\u01f4\x00\u0504\u05c4\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u0400\x00\u0400\u0200\u03f7\u0200\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u0200\u0200\u0200\u03f7\x00".charCodeAt(o)&a)!==0)p+=A.G(o)
else p=p+"%"+n[o>>>4&15]+n[o&15]}return p.charCodeAt(0)==0?p:p},
ua(){return A.bj(new Error())},
wD(a){var s=Math.abs(a),r=a<0?"-":""
if(s>=1000)return""+a
if(s>=100)return r+"0"+s
if(s>=10)return r+"00"+s
return r+"000"+s},
tg(a){if(a>=100)return""+a
if(a>=10)return"0"+a
return"00"+a},
fE(a){if(a>=10)return""+a
return"0"+a},
wR(a,b){var s,r
for(s=0;s<3;++s){r=a[s]
if(r.b===b)return r}throw A.h(A.iR(b,"name","No enum value with that name"))},
fL(a){if(typeof a=="number"||A.V(a)||a==null)return J.bk(a)
if(typeof a=="string")return JSON.stringify(a)
return A.u0(a)},
tm(a,b){A.bB(a,"error",t.K)
A.bB(b,"stackTrace",t.gl)
A.wS(a,b)},
fn(a){return new A.fm(a)},
aG(a,b){return new A.be(!1,null,b,a)},
iR(a,b,c){return new A.be(!0,a,b,c)},
c6(a,b){return a},
u3(a,b){return new A.cf(null,null,!0,a,b,"Value not in range")},
ag(a,b,c,d,e){return new A.cf(b,c,!0,a,d,"Invalid value")},
xW(a,b,c,d){if(a<b||a>c)throw A.h(A.ag(a,b,c,d,null))
return a},
av(a,b,c){if(0>a||a>c)throw A.h(A.ag(a,0,c,"start",null))
if(b!=null){if(a>b||b>c)throw A.h(A.ag(b,a,c,"end",null))
return b}return c},
aj(a,b){if(a<0)throw A.h(A.ag(a,0,null,b,null))
return a},
jS(a,b,c,d){return new A.fW(b,!0,a,d,"Index out of range")},
ay(a){return new A.et(a)},
ui(a){return new A.hz(a)},
aW(a){return new A.ch(a)},
a3(a){return new A.fB(a)},
bH(a,b,c){return new A.a7(a,b,c)},
xa(a,b,c){var s,r
if(A.rQ(a)){if(b==="("&&c===")")return"(...)"
return b+"..."+c}s=A.b([],t.s)
$.b1.push(a)
try{A.zA(a,s)}finally{if(0>=$.b1.length)return A.a($.b1,-1)
$.b1.pop()}r=A.rb(b,s,", ")+c
return r.charCodeAt(0)==0?r:r},
r0(a,b,c){var s,r
if(A.rQ(a))return b+"..."+c
s=new A.bx(b)
$.b1.push(a)
try{r=s
r.a=A.rb(r.a,a,", ")}finally{if(0>=$.b1.length)return A.a($.b1,-1)
$.b1.pop()}s.a+=c
r=s.a
return r.charCodeAt(0)==0?r:r},
zA(a,b){var s,r,q,p,o,n,m,l=a.gn(a),k=0,j=0
for(;;){if(!(k<80||j<3))break
if(!l.k())return
s=A.r(l.gl())
b.push(s)
k+=s.length+2;++j}if(!l.k()){if(j<=5)return
if(0>=b.length)return A.a(b,-1)
r=b.pop()
if(0>=b.length)return A.a(b,-1)
q=b.pop()}else{p=l.gl();++j
if(!l.k()){if(j<=4){b.push(A.r(p))
return}r=A.r(p)
if(0>=b.length)return A.a(b,-1)
q=b.pop()
k+=r.length+2}else{o=l.gl();++j
for(;l.k();p=o,o=n){n=l.gl();++j
if(j>100){for(;;){if(!(k>75&&j>3))break
if(0>=b.length)return A.a(b,-1)
k-=b.pop().length+2;--j}b.push("...")
return}}q=A.r(p)
r=A.r(o)
k+=r.length+q.length+4}}if(j>b.length+2){k+=5
m="..."}else m=null
for(;;){if(!(k>80&&b.length>3))break
if(0>=b.length)return A.a(b,-1)
k-=b.pop().length+2
if(m==null){k+=5
m="..."}}if(m!=null)b.push(m)
b.push(q)
b.push(r)},
tS(a,b,c,d,e){return new A.cv(a,b.j("@<0>").X(c).X(d).X(e).j("cv<1,2,3,4>"))},
ej(a,b,c,d,e,f,g){var s
if(B.e===c)return A.ue(J.W(a),J.W(b),$.d3())
if(B.e===d){s=J.W(a)
b=J.W(b)
c=J.W(c)
return A.dq(A.a9(A.a9(A.a9($.d3(),s),b),c))}if(B.e===e){s=J.W(a)
b=J.W(b)
c=J.W(c)
d=J.W(d)
return A.dq(A.a9(A.a9(A.a9(A.a9($.d3(),s),b),c),d))}if(B.e===f){s=J.W(a)
b=J.W(b)
c=J.W(c)
d=J.W(d)
e=J.W(e)
return A.dq(A.a9(A.a9(A.a9(A.a9(A.a9($.d3(),s),b),c),d),e))}if(B.e===g){s=J.W(a)
b=J.W(b)
c=J.W(c)
d=J.W(d)
e=J.W(e)
f=J.W(f)
return A.dq(A.a9(A.a9(A.a9(A.a9(A.a9(A.a9($.d3(),s),b),c),d),e),f))}s=J.W(a)
b=J.W(b)
c=J.W(c)
d=J.W(d)
e=J.W(e)
f=J.W(f)
g=J.W(g)
g=A.dq(A.a9(A.a9(A.a9(A.a9(A.a9(A.a9(A.a9($.d3(),s),b),c),d),e),f),g))
return g},
xB(a){var s,r,q=$.d3()
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.i)(a),++r)q=A.a9(q,J.W(a[r]))
return A.dq(q)},
xC(a){var s,r,q,p,o
for(s=a.gn(a),r=0,q=0;s.k();){p=J.W(s.gl())
o=((p^p>>>16)>>>0)*569420461>>>0
o=((o^o>>>15)>>>0)*3545902487>>>0
r=r+((o^o>>>15)>>>0)&1073741823;++q}return A.ue(r,q,0)},
y_(a){return new A.ap(a)},
uO(a,b){return 65536+((a&1023)<<10)+(b&1023)},
fD:function fD(a,b,c){this.a=a
this.b=b
this.c=c},
bq:function bq(a){this.a=a},
mE:function mE(){},
a4:function a4(){},
fm:function fm(a){this.a=a},
bV:function bV(){},
be:function be(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
cf:function cf(a,b,c,d,e,f){var _=this
_.e=a
_.f=b
_.a=c
_.b=d
_.c=e
_.d=f},
fW:function fW(a,b,c,d,e){var _=this
_.f=a
_.a=b
_.b=c
_.c=d
_.d=e},
et:function et(a){this.a=a},
hz:function hz(a){this.a=a},
ch:function ch(a){this.a=a},
fB:function fB(a){this.a=a},
ha:function ha(){},
en:function en(){},
mF:function mF(a){this.a=a},
a7:function a7(a,b,c){this.a=a
this.b=b
this.c=c},
k:function k(){},
ao:function ao(a,b,c){this.a=a
this.b=b
this.$ti=c},
ab:function ab(){},
m:function m(){},
il:function il(){},
ap:function ap(a){this.a=a},
cM:function cM(a){var _=this
_.a=a
_.c=_.b=0
_.d=-1},
bx:function bx(a){this.a=a},
AY(){return v.G},
xd(a){return a},
ws(a){return a},
y1(a){return a},
kJ:function kJ(a){this.a=a},
yZ(a,b,c){if(c>=1)return a.$1(b)
return a.$0()},
fd(a,b){var s=new A.A($.E,b.j("A<0>")),r=new A.b4(s,b.j("b4<0>"))
a.then(A.dE(new A.qv(r),1),A.dE(new A.qw(r),1))
return s},
v1(a){return a==null||typeof a==="boolean"||typeof a==="number"||typeof a==="string"||a instanceof Int8Array||a instanceof Uint8Array||a instanceof Uint8ClampedArray||a instanceof Int16Array||a instanceof Uint16Array||a instanceof Int32Array||a instanceof Uint32Array||a instanceof Float32Array||a instanceof Float64Array||a instanceof ArrayBuffer||a instanceof DataView},
vo(a){if(A.v1(a))return a
return new A.q_(new A.eD(t.mp)).$1(a)},
qv:function qv(a){this.a=a},
qw:function qw(a){this.a=a},
q_:function q_(a){this.a=a},
ep:function ep(a,b){this.a=a
this.b=b},
tl(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g=b.length,f=g!==0
if(f){if(0>=g)return A.a(b,0)
s=b[0]*2}else s=J.J(a)
r=A.tj(a,0,s,2,null,!0)
q=A.b([],t.t)
if(r!=null){g=r.e
g===$&&A.e()
p=r.d
p===$&&A.e()
p=g===p
g=p}else g=!0
if(g)return q
if(f)r=A.wG(a,b,r,2)
g=J.l(a)
if(g.gi(a)>160){o=g.h(a,0)
n=g.h(a,1)
for(m=n,l=o,k=2;k<s;k+=2){j=g.h(a,k)
i=g.h(a,k+1)
if(j<l)l=j
if(i<m)m=i
if(j>o)o=j
if(i>n)n=i}h=Math.max(o-l,n-m)
h=h!==0?1/h:0}else{l=0
m=0
h=5e-324}A.fG(r,q,2,l,m,h,-2147483648)
return q},
fG(a,b,c,d,e,f,g){var s,r,q,p,o
if(a==null)return
s=g===-2147483648
if(s&&f!==5e-324)A.wJ(a,d,e,f)
r=f!==5e-324
q=a
for(;;){p=a.d
p===$&&A.e()
o=a.e
o===$&&A.e()
if(!(p!==o))break
A:{if(r?A.wM(a,d,e,f):A.wL(a)){b.push(B.a.O(p.a,c))
b.push(B.a.O(a.a,c))
b.push(B.a.O(o.a,c))
A.fI(a)
p=o.e
p===$&&A.e()
q=p
a=q
break A}if(o===q){if(s)A.fG(A.cx(o,null),b,c,d,e,f,1)
else if(g===1){s=A.cx(o,null)
s.toString
A.fG(A.wF(s,b,c),b,c,d,e,f,2)}else if(g===2)A.wQ(o,b,c,d,e,f)
break}a=o}}},
wQ(a,b,c,d,e,f){var s,r,q,p,o,n,m,l,k=-2147483648,j=a
do{s=j.e
s===$&&A.e()
s=s.e
s===$&&A.e()
r=j.a
q=j.b
p=j.c
o=s
for(;;){s=j.d
s===$&&A.e()
if(!(o!==s))break
n=o.a
m=!1
if(r!==n)if(j.e.a!==n)if(s.a!==n)if(!A.wK(j,o)){s=!1
if(A.fH(j,o))if(A.fH(o,j))if(A.wN(j,o)){s=j.d
n=o.d
n===$&&A.e()
s=A.ah(s,j,n)!==0||A.ah(j,n,o)!==0}if(!s)if(q===o.b&&p===o.c)if(A.ah(j.d,j,j.e)>0){s=o.d
s===$&&A.e()
n=o.e
n===$&&A.e()
n=A.ah(s,o,n)>0
s=n}else s=m
else s=m
else s=!0}else s=m
else s=m
else s=m
else s=m
if(s){l=A.tk(j,o)
s=A.cx(j,j.e)
s.toString
r=l.e
r===$&&A.e()
r=A.cx(l,r)
r.toString
A.fG(s,b,c,d,e,f,k)
A.fG(r,b,c,d,e,f,k)
return}s=o.e
s===$&&A.e()
o=s}j=j.e}while(j!==a)},
wN(a,b){var s,r,q,p,o=(a.b+b.b)/2,n=(a.c+b.c)/2,m=a,l=!1
do{s=m.c
r=m.e
r===$&&A.e()
q=r.c
if(s>n!==q>n){p=m.b
p=o<(r.b-p)*(n-s)/(q-s)+p
s=p}else s=!1
if(s)l=!l
if(r!==a){m=r
continue}else break}while(!0)
return l},
wK(a,b){var s,r,q,p=a.a,o=b.a,n=a
do{s=n.a
if(s!==p){r=n.e
r===$&&A.e()
q=r.a
s=q!==p&&s!==o&&q!==o&&A.ti(n,r,a,b)}else s=!1
if(s)return!0
s=n.e
s===$&&A.e()
if(s!==a){n=s
continue}else break}while(!0)
return!1},
ti(a,b,c,d){var s,r,q,p,o=a.b,n=c.b
if(!(o===n&&a.c===c.c&&b.b===d.b&&b.c===d.c))o=o===d.b&&a.c===d.c&&n===b.b&&c.c===b.c
else o=!0
if(o)return!0
o=A.ah(a,b,c)
if(o>0)s=1
else s=o<0?-1:0
o=A.ah(a,b,d)
if(o>0)r=1
else r=o<0?-1:0
o=A.ah(c,d,a)
if(o>0)q=1
else q=o<0?-1:0
o=A.ah(c,d,b)
if(o>0)p=1
else p=o<0?-1:0
if(s!==r&&q!==p)return!0
if(s===0&&A.j3(a,c,b))return!0
if(r===0&&A.j3(a,d,b))return!0
if(q===0&&A.j3(c,a,d))return!0
if(p===0&&A.j3(c,b,d))return!0
return!1},
j3(a,b,c){var s=b.b,r=a.b,q=c.b,p=!1
if(s<=Math.max(r,q))if(s>=Math.min(r,q)){s=b.c
r=a.c
q=c.c
s=s<=Math.max(r,q)&&s>=Math.min(r,q)}else s=p
else s=p
return s},
wF(a,b,c){var s,r,q,p=a
do{s=p.d
s===$&&A.e()
r=p.e
r===$&&A.e()
q=r.e
q===$&&A.e()
if(!(s.b===q.b&&s.c===q.c)&&A.ti(s,p,r,q)&&A.fH(s,q)&&A.fH(q,s)){b.push(B.a.O(s.a,c))
b.push(B.a.O(p.a,c))
b.push(B.a.O(q.a,c))
A.fI(p)
A.fI(p.e)
p=q
a=p}s=p.e
s===$&&A.e()
if(s!==a){p=s
continue}else break}while(!0)
return A.cx(s,null)},
wL(a){var s,r,q,p,o,n,m,l,k,j=a.d
j===$&&A.e()
s=a.e
s===$&&A.e()
if(A.ah(j,a,s)>=0)return!1
r=s.e
r===$&&A.e()
for(q=j.b,p=j.c,o=a.b,n=a.c,m=s.b,s=s.c,l=r;l!==j;l=r){if(A.dQ(q,p,o,n,m,s,l.b,l.c)){r=l.d
r===$&&A.e()
k=l.e
k===$&&A.e()
k=A.ah(r,l,k)>=0
r=k}else r=!1
if(r)return!1
r=l.e
r===$&&A.e()}return!0},
wM(a,a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=a.d
b===$&&A.e()
s=a.e
s===$&&A.e()
if(A.ah(b,a,s)>=0)return!1
r=b.b
q=a.b
if(r<q){p=s.b
o=r<p?r:p}else{p=s.b
o=q<p?q:p}b=b.c
n=a.c
if(b<n){s=s.c
m=b<s?b:s}else{s=s.c
m=n<s?n:s}if(r>q)l=r>p?r:p
else l=q>p?q:p
if(b>n)k=b>s?b:s
else k=n>s?n:s
j=A.qW(o,m,a0,a1,a2)
i=A.qW(l,k,a0,a1,a2)
h=a.w
g=a.x
f=a.d
e=a.e
for(;;){if(!(h!=null&&h.f>=j&&g!=null&&g.f<=i))break
d=!1
if(h!==f)if(h!==e)if(A.dQ(r,b,q,n,p,s,h.b,h.c)){d=h.d
d===$&&A.e()
c=h.e
c===$&&A.e()
c=A.ah(d,h,c)>=0
d=c}if(d)return!1
h=h.w
d=!1
if(g!==f)if(g!==e)if(A.dQ(r,b,q,n,p,s,g.b,g.c)){d=g.d
d===$&&A.e()
c=g.e
c===$&&A.e()
c=A.ah(d,g,c)>=0
d=c}if(d)return!1
g=g.x}for(;;){if(!(h!=null&&h.f>=j))break
d=!1
if(h!==f)if(h!==e)if(A.dQ(r,b,q,n,p,s,h.b,h.c)){d=h.d
d===$&&A.e()
c=h.e
c===$&&A.e()
c=A.ah(d,h,c)>=0
d=c}if(d)return!1
h=h.w}for(;;){if(!(g!=null&&g.f<=i))break
d=!1
if(g!==f)if(g!==e)if(A.dQ(r,b,q,n,p,s,g.b,g.c)){d=g.d
d===$&&A.e()
c=g.e
c===$&&A.e()
c=A.ah(d,g,c)>=0
d=c}if(d)return!1
g=g.x}return!0},
qW(a,b,c,d,e){var s=B.b.D(32767*(a-c)*e),r=B.b.D(32767*(b-d)*e)
s=(s|s<<8)&16711935
s=(s|s<<4)&252645135
s=(s|s<<2)&858993459
r=(r|r<<8)&16711935
r=(r|r<<4)&252645135
r=(r|r<<2)&858993459
return((s|s<<1)&1431655765|((r|r<<1)&1431655765)<<1)>>>0},
wJ(a,b,c,d){var s,r=a
do{if(r.f===5e-324)r.f=A.qW(r.b,r.c,b,c,d)
s=r.d
s===$&&A.e()
r.w=s
s=r.e
s===$&&A.e()
r.x=s
if(s!==a){r=s
continue}else break}while(!0)
s.w=s.w.x=null
A.wP(s)},
wP(a){var s,r,q,p,o,n,m,l,k,j,i,h=1
do{for(s=a,a=null,r=0,q=null;s!=null;s=p){++r
for(p=s,o=0,n=0;n<h;++n){++o
p=p.x
if(p==null)break}m=h
for(;;){if(o<=0)l=m>0&&p!=null
else l=!0
if(!l)break
if(o===0){k=p.x;--m
j=p
p=k}else if(m===0||p==null){i=s.x;--o
j=s
s=i}else if(s.f<=p.f){i=s.x;--o
j=s
s=i}else{k=p.x;--m
j=p
p=k}if(q!=null)q.x=j
else a=j
j.w=q
q=j}}q.x=null
h*=2}while(r>1)
return a},
wG(a,b,c,d){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=A.b([],t.eB),e=b.length
for(s=J.l(a),r=e-1,q=0;q<e;q=l){p=b.length
if(!(q<p))return A.a(b,q)
o=b[q]
if(q<r){n=q+1
if(!(n<p))return A.a(b,n)
m=b[n]*d}else m=s.gi(a)
l=q+1
k=A.tj(a,o*d,m,d,l,!1)
p=k==null
if(p)o=null
else{o=k.e
o===$&&A.e()}if(k==o)if(!p)k.r=!0
k.toString
f.push(A.wI(k))}B.c.au(f,new A.j2())
for(s=f.length,j=0;j<f.length;f.length===s||(0,A.i)(f),++j,c=r){i=f[j]
h=A.wH(i,c)
if(h!=null){g=A.tk(h,i)
r=h.e
r===$&&A.e()
A.cx(h,r)
r=g.e
r===$&&A.e()
A.cx(g,r)}r=c.e
r===$&&A.e()
r=A.cx(c,r)
r.toString}return c},
cx(a,b){var s,r,q,p,o,n,m,l
if(b==null)b=a
s=a
do{r=s.d
r===$&&A.e()
q=r.y
p=s.y
o=s.e
o===$&&A.e()
n=o.y
m=!1
if(!s.r){l=s.b
if(!(l===o.b&&s.c===o.c))l=r.b===l&&r.c===s.c
else l=!0
if(l)m=!0
else if(q!=null||q!==0||n!=null||n!==0||q==n||q!=p)m=A.ah(r,s,o)===0}if(m){A.fI(s)
s=s.d
r=s.e
r===$&&A.e()
if(s===r){b=s
break}b=s}else s=o}while(m||s!==b)
return b},
ah(a,b,c){var s=b.c,r=b.b
return(s-a.c)*(c.b-r)-(r-a.b)*(c.c-s)},
tk(a,b){var s,r=A.rk(a.a,a.b,a.c),q=A.rk(b.a,b.b,b.c),p=a.e
p===$&&A.e()
s=b.d
s===$&&A.e()
r.y=a.y
q.y=b.y
a.e=b
b.d=a
r.e=p
q.e=p.d=r
s.e=r.d=q
q.d=s
return q},
wH(a,b){var s,r,q,p,o,n,m,l,k,j,i,h=a.b,g=a.c,f=b,e=-17976931348623157e292,d=null
do{s=f.c
if(g<=s){r=f.e
r===$&&A.e()
r=g>=r.c}else r=!1
if(r){r=f.b
q=f.e
q===$&&A.e()
p=q.b
o=q.c
n=r+(g-s)*(p-r)/(o-s)
if(n<=h&&n>e){if(n===h){if(g===s)return f
if(g===o)return q}if(r<p)d=f
else d=q
e=n}}s=f.e
s===$&&A.e()
if(s!==b){f=s
continue}else break}while(!0)
if(d==null)return null
if(h===e)return d
m=d.b
l=d.c
s=g<l
k=d
f=k
j=17976931348623157e292
do{r=f.b
q=!1
if(h>=r)if(r>=m){q=s?h:e
p=s?e:h
p=A.dQ(q,g,m,l,p,g,r,f.c)
q=p}if(q){i=Math.abs(g-f.c)/(h-r)
q=!1
if(A.fH(f,a))if(!(i<j))if(i===j){p=k.b
if(!(r>p))if(r===p){r=k.d
r===$&&A.e()
p=f.d
p===$&&A.e()
if(A.ah(r,k,p)<0){r=f.e
r===$&&A.e()
q=k.e
q===$&&A.e()
q=A.ah(r,k,q)<0
r=q}else r=q}else r=q
else r=!0}else r=q
else r=!0
else r=q
if(r){j=i
k=f}}r=f.e
r===$&&A.e()
if(r!==d){f=r
continue}else break}while(!0)
return k},
fH(a,b){var s,r=a.d
r===$&&A.e()
s=a.e
s===$&&A.e()
if(A.ah(r,a,s)<0)r=A.ah(a,b,s)>=0&&A.ah(a,r,b)>=0
else r=A.ah(a,b,r)<0||A.ah(a,s,b)<0
return r},
dQ(a,b,c,d,e,f,g,h){var s,r,q=e-g,p=b-h,o=a-g,n=f-h
if(q*p-o*n>=0){s=d-h
r=c-g
q=o*s-r*p>=0&&r*n-q*s>=0}else q=!1
return q},
wI(a){var s,r,q=a,p=q
do{s=p.b
r=q.b
if(!(s<r))s=s===r&&p.c<q.c
else s=!0
if(s)q=p
s=p.e
s===$&&A.e()
if(s!==a){p=s
continue}else break}while(!0)
return q},
tj(a,b,c,d,e,f){var s,r,q=null
if(f===A.wO(a,b,c,d)>0)for(s=J.l(a),r=b;r<c;r+=d){q=A.th(r,s.h(a,r),s.h(a,r+1),q)
q.y=e}else for(r=c-d,s=J.l(a);r>=b;r-=d){q=A.th(r,s.h(a,r),s.h(a,r+1),q)
q.y=e}if(q!=null){s=q.e
s===$&&A.e()
s=q.b===s.b&&q.c===s.c}else s=!1
if(s){A.fI(q)
s=q.e
s===$&&A.e()
s.y=e
q=s}return q},
fI(a){var s,r=a.e
r===$&&A.e()
s=a.d
s===$&&A.e()
r.d=s
a.d.e=r
r=a.w
if(r!=null)r.x=a.x
s=a.x
if(s!=null)s.w=r},
th(a,b,c,d){var s,r=A.rk(a,b,c)
if(d==null){r.d=r
r.e=r}else{s=d.e
s===$&&A.e()
r.e=s
r.d=d
d.e=d.e.d=r}return r},
wO(a,b,c,d){var s,r,q,p,o=c-d
for(s=J.l(a),r=b,q=0;r<c;p=r+d,o=r,r=p)q+=(s.h(a,o)-s.h(a,r))*(s.h(a,r+1)+s.h(a,o+1))
return q},
rk(a,b,c){return new A.co(a,b,c)},
j2:function j2(){},
co:function co(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.e=_.d=$
_.f=5e-324
_.r=!1
_.y=_.x=_.w=null},
x1(b0){var s=b0[0],r=b0[1],q=b0[2],p=b0[3],o=b0[4],n=b0[5],m=b0[6],l=b0[7],k=b0[8],j=b0[9],i=b0[10],h=b0[11],g=b0[12],f=b0[13],e=b0[14],d=b0[15],c=s*n-r*o,b=s*m-q*o,a=s*l-p*o,a0=r*m-q*n,a1=r*l-p*n,a2=q*l-p*m,a3=k*f-j*g,a4=k*e-i*g,a5=k*d-h*g,a6=j*e-i*f,a7=j*d-h*f,a8=i*d-h*e,a9=1/(c*a8-b*a7+a*a6+a0*a5-a1*a4+a2*a3)
return new Float64Array(A.N(A.b([(n*a8-m*a7+l*a6)*a9,(q*a7-r*a8-p*a6)*a9,(f*a2-e*a1+d*a0)*a9,(i*a1-j*a2-h*a0)*a9,(m*a5-o*a8-l*a4)*a9,(s*a8-q*a5+p*a4)*a9,(e*a-g*a2-d*b)*a9,(k*a2-i*a+h*b)*a9,(o*a7-n*a5+l*a3)*a9,(r*a5-s*a7-p*a3)*a9,(g*a1-f*a+d*c)*a9,(j*a-k*a1-h*c)*a9,(n*a4-o*a6-m*a3)*a9,(s*a6-r*a4+q*a3)*a9,(f*b-g*a0-e*c)*a9,(k*a0-j*b+i*c)*a9],t.n)))},
qZ:function qZ(a,b){var _=this
_.a=a
_.at=_.x=_.w=_.r=_.f=_.e=_.d=_.c=$
_.ax=b},
jy:function jy(a,b,c){this.a=a
this.b=b
this.c=c},
jw:function jw(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o
_.ay=p
_.ch=q},
jx:function jx(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
jv:function jv(){},
y4(a){var s=J.l(a)
return s.h(a,1)<-32767.5||s.h(a,1)>32766.5},
vn(a,b,c,d){var s,r,q,p,o,n,m,l,k,j,i=t.n,h=A.b([],i),g=A.b([],i),f=new A.pZ(d,g)
for(i=a.length,s=b;s<c;++s){r=s*2
if(!(r<i))return A.a(a,r)
q=a[r]
p=r+1
if(!(p<i))return A.a(a,p)
o=a[p]
if(s>b){p=r-2
if(!(p>=0&&p<i))return A.a(a,p)
n=a[p];--r
if(!(r>=0&&r<i))return A.a(a,r)
m=a[r]
B.c.S(g)
f.$2(n,q)
f.$2(m,o)
B.c.bj(g)
for(r=g.length,p=q-n,l=o-m,k=0;k<g.length;g.length===r||(0,A.i)(g),++k){j=g[k]
h.push(n+p*j)
h.push(m+l*j)}}h.push(q)
h.push(o)}return new Float64Array(A.N(h))},
hm:function hm(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
pZ:function pZ(a,b){this.a=a
this.b=b},
xm(a){var s,r,q,p,o,n,m,l=t.aM,k=A.T(a,l)
B.c.au(k,new A.kw())
s=new A.kx()
r=t.h
q=A.b([],r)
p=A.b([],r)
for(r=k.length,o=0;o<k.length;k.length===r||(0,A.i)(k),++o){n=k[o]
for(;;){m=q.length
if(m>=2){m=s.$3(q[m-2],B.c.gF(q),n)
if(typeof m!=="number")return m.h9()
m=m<=0}else m=!1
if(!m)break
if(0>=q.length)return A.a(q,-1)
q.pop()}q.push(n)}for(r=A.a2(k).j("as<1>"),k=new A.as(k,r),k=new A.ad(k,k.gi(0),r.j("ad<a0.E>")),r=r.j("a0.E");k.k();){n=k.d
if(n==null)n=r.a(n)
for(;;){m=p.length
if(m>=2){m=s.$3(p[m-2],B.c.gF(p),n)
if(typeof m!=="number")return m.h9()
m=m<=0}else m=!1
if(!m)break
if(0>=p.length)return A.a(p,-1)
p.pop()}p.push(n)}l=A.T(B.c.I(q,0,q.length-1),l)
B.c.v(l,B.c.I(p,0,p.length-1))
return l},
xn(a,b){var s=a.a[0],r=b.a[0]
if(s<r)s=-1
else s=s>r?1:0
return s},
uz(a,b,c){var s,r,q=(c-b)/10
for(s=0,r=0;r<10;++r)s+=q*Math.pow(Math.cos(b+(r+0.5)*q),a)
return s},
fJ:function fJ(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
kv:function kv(a,b,c,d,e,f,g,h,i,j,k){var _=this
_.a=$
_.b=a
_.c=b
_.d=c
_.e=d
_.f=e
_.r=f
_.w=g
_.x=h
_.y=i
_.z=j
_.ay=k
_.R8=_.p4=_.p3=_.p2=_.k3=_.k2=_.k1=_.id=_.go=_.fy=_.fx=_.fr=_.dy=_.dx=_.db=_.cy=_.cx=_.CW=_.ch=$},
kA:function kA(a){this.a=a},
ky:function ky(a){this.a=a},
kz:function kz(a,b){this.a=a
this.b=b},
kw:function kw(){},
kx:function kx(){},
n6:function n6(a,b){this.a=a
this.b=b},
nL:function nL(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
mC:function mC(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
nC:function nC(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=$},
mX:function mX(a){var _=this
_.a=a
_.b=1/0
_.c=-1/0
_.d=1/0
_.e=-1/0},
kL:function kL(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
qO(a){var s,r,q,p,o,n,m
if(!t.j.b(a))return null
s=A.b([],t.s)
for(r=J.t7(a,t.N),q=J.D(r.a),r=r.$ti,p=new A.ds(q,r.j("ds<1>")),r=r.c;p.k();){o=r.a(q.gl())
if(B.d.t(o,"{s}"))for(n=0;n<3;++n){m=B.cf[n]
s.push(A.qN(o,"{s}",m,0))}else s.push(o)}return s.length===0?null:B.c.aj(s," ")},
qA(a,b,c){return A.Bz(a,b,c)},
Bz(a,b,c){var s=0,r=A.O(t.mJ),q,p=2,o=[],n,m,l,k,j,i,h
var $async$qA=A.P(function(d,e){if(d===1){o.push(e)
s=p}for(;;)switch(s){case 0:j=a.a
i=j==null?null:j+"/source-"+A.f5(new A.bo(b),2166136261)+".json"
p=4
s=7
return A.B(a.dN(b,c,B.bp),$async$qA)
case 7:n=e
m=n.cq(b)
l=A.vB(b,B.G.cl(m))
if(i!=null)A.qS(i,m).aB(new A.qB(),new A.qC(),t.H)
q=l
s=1
break
p=2
s=6
break
case 4:p=3
h=o.pop()
throw h
s=6
break
case 3:s=2
break
case 6:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$qA,r)},
vB(a,b){var s,r,q,p,o,n=null,m="The TileJSON at ",l=B.p.cm(b,n)
if(!t.lb.b(l))throw A.h(A.bH(m+a+" is not an object",n,n))
s=A.qO(l.h(0,"tiles"))
if(s==null)s=A.Z(A.bH(m+a+" lists no tiles",n,n))
r=l.h(0,"maxzoom")
A:{if(typeof r=="number"){q=B.b.D(r)
break A}q=n
break A}p=l.h(0,"attribution")
B:{if(typeof p=="string"){o=A.qM(p,"\n"," ")
break B}o=n
break B}return new A.i9(o,q,s)},
BU(a,b,c,d){var s,r,q,p,o,n=a.split(" "),m=n.length,l=B.a.N(c+d,m),k=A.b([],t.s)
for(s=""+d,r=""+c,q=""+b,p=0;p<m;++p){o=n[B.a.N(l+p,m)]
o=A.qN(o,"{z}",q,0)
o=A.qN(o,"{x}",r,0)
k.push(A.qN(o,"{y}",s,0))}return k},
qf(a,b,c,d,e,f,g){return A.AW(a,b,c,d,e,f,g)},
AW(a,b,c,d,e,f,a0){var s=0,r=A.O(t.l_),q,p=2,o=[],n,m,l,k,j,i,h,g
var $async$qf=A.P(function(a1,a2){if(a1===1){o.push(a2)
s=p}for(;;)switch(s){case 0:i=A.BU(b,c,d,e)
h=0
case 3:n=J.j(h,J.J(i)-1)
p=6
s=9
return A.B(a.h4(J.F(i,h),f,a0),$async$qf)
case 9:m=a2
l=m.a
if(n||J.j(l,200)||J.j(l,204)||J.j(l,404)){k=new A.f(J.F(i,h),m)
q=k
s=1
break}p=2
s=8
break
case 6:p=5
g=o.pop()
if(A.aq(g) instanceof A.dK)throw g
else if(n)throw g
s=8
break
case 5:s=2
break
case 8:k=h
if(typeof k!=="number"){q=k.af()
s=1
break}h=k+1
s=3
break
case 4:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$qf,r)},
qB:function qB(){},
qC:function qC(){},
eu:function eu(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
mk:function mk(){},
tD(a,b){return new A.e1(a,b)},
bw:function bw(a,b){this.a=a
this.b=b},
e1:function e1(a,b){this.a=a
this.b=b},
fu:function fu(a){this.a=!1
this.b=a},
dK:function dK(){},
o4(a,b){return A.za(a,b)},
za(a,b){var s=0,r=A.O(t.mU),q,p=2,o=[],n,m,l,k,j,i
var $async$o4=A.P(function(c,d){if(c===1){o.push(d)
s=p}for(;;)switch(s){case 0:k=A.rp(v.G.vmapFetched)
j=A.rp(k==null?null:k[a])
if(j==null){q=null
s=1
break}k.toString
delete k[a]
p=4
s=7
return A.B(A.fd(j,t.m).l4(b),$async$o4)
case 7:n=d
m=n.ok?n:null
q=m
s=1
break
p=2
s=6
break
case 4:p=3
i=o.pop()
if(A.aq(i) instanceof A.es)throw i
else{q=null
s=1
break}s=6
break
case 3:s=2
break
case 6:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$o4,r)},
Bx(a){return A.Z(A.ay("There are no files in a browser"))},
qS(a,b){var s=0,r=A.O(t.H)
var $async$qS=A.P(function(c,d){if(c===1)return A.K(d,r)
for(;;)switch(s){case 0:return A.L(null,r)}})
return A.M($async$qS,r)},
rN(a){var s=0,r=A.O(t.H)
var $async$rN=A.P(function(b,c){if(b===1)return A.K(c,r)
for(;;)switch(s){case 0:return A.L(null,r)}})
return A.M($async$rN,r)},
qg(a){var s=0,r=A.O(t.p),q,p,o,n
var $async$qg=A.P(function(b,c){if(b===1)return A.K(c,r)
for(;;)switch(s){case 0:p=v.G
o=new p.Blob(A.b([a],t.aA)).stream().pipeThrough(new p.DecompressionStream("gzip"))
n=A
s=3
return A.B(A.fd(new p.Response(o).arrayBuffer(),t.a),$async$qg)
case 3:q=n.r6(c,0,null)
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$qg,r)},
iy(a,b,c){var s=0,r=A.O(t.K),q,p,o
var $async$iy=A.P(function(d,e){if(d===1)return A.K(e,r)
for(;;)switch(s){case 0:if(!$.w5()){q=A.aA(a)
s=1
break}p=v.G
o=A
s=3
return A.B(A.fd(p.createImageBitmap(new p.ImageData(A.A8(a),b,c)),t.m),$async$iy)
case 3:q=new o.ec(e)
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$iy,r)},
A8(a){var s,r,q,p,o=a.length,n=new Uint8ClampedArray(o)
for(s=0;s<o;s+=4){r=s+3
if(!(r<o))return A.a(a,r)
q=a[r]
if(q===0)continue
n[s]=B.a.O(a[s]*255,q)
p=s+1
if(!(p<o))return A.a(a,p)
n[p]=B.a.O(a[p]*255,q)
p=s+2
if(!(p<o))return A.a(a,p)
n[p]=B.a.O(a[p]*255,q)
n[r]=q}return n},
aA(a){var s
if(a.byteLength===J.t2(J.qU(a)))s=a
else A:{if(t.pk.b(a)){s=new Float32Array(A.N(a))
break A}if(t.hM.b(a)){s=new Uint16Array(A.N(a))
break A}if(t.mC.b(a)){s=new Uint32Array(A.N(a))
break A}s=a
break A}return s},
eh:function eh(a){this.a=a},
kG:function kG(a,b){this.a=a
this.b=b},
kH:function kH(a,b){this.a=a
this.b=b},
kI:function kI(a){this.a=a},
jg:function jg(a){this.a=a},
ry(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=null,d=new A.bx(""),c=[null]
for(s=J.D(a),r=t.e7,q=t.f,p=t.bW,o=t.p,n=t.Z,m=t.mC,l=t.hM,k=t.pk;s.k();){j=s.gl()
if(j==null){d.a+="n"
c.push(e)
continue}i=A.V(j)
h=i?j:e
if(i){d.a+="b"
c.push(h)
continue}i=typeof j=="string"
h=i?j:e
if(i){d.a+="s"
c.push(h)
continue}i=A.b9(j)
h=i?j:e
if(i){d.a+="i"
c.push(h)
continue}i=typeof j=="number"
h=i?j:e
if(i){d.a+="d"
c.push(h)
continue}i=k.b(j)
h=i?j:e
if(i){d.a+="F"
c.push(A.f8(h,h,b))
continue}i=l.b(j)
h=i?j:e
if(i){d.a+="S"
c.push(A.f8(h,h,b))
continue}i=m.b(j)
h=i?j:e
if(i){d.a+="W"
c.push(A.f8(h,h,b))
continue}i=n.b(j)
h=i?j:e
if(i){d.a+="D"
c.push(A.f8(h,h,b))
continue}i=o.b(j)
h=i?j:e
if(i){d.a+="U"
c.push(A.f8(h,h,b))
continue}i=p.b(j)
h=i?j:e
if(i){d.a+="I"
c.push(A.f8(h,h,b))
continue}i=j instanceof A.ec
h=i?j:e
if(i){d.a+="o"
i=h.a
c.push(i)
b.push(i)
continue}i=q.b(j)
h=i?j:e
if(i){d.a+="m"
i=[]
for(g=h.ga6(),g=g.gn(g);g.k();){f=g.gl()
B.c.v(i,[f.a,f.b])}c.push(A.ry(i,b))
continue}i=r.b(j)
h=i?j:e
if(i){d.a+="l"
c.push(A.ry(h,b))
continue}throw A.h(A.aG("A "+J.t3(j).p(0)+" cannot be sent to a worker",e))}s=d.a
if(0>=c.length)return A.a(c,0)
c[0]=s.charCodeAt(0)==0?s:s
return c},
f8(a,b,c){var s
if(a.byteOffset===0&&a.byteLength===J.t2(J.qU(a))&&a.byteLength>0){s=t.a.a(J.qU(a))
if(!B.c.aa(c,new A.oq(s)))c.push(s)}return b},
ru(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f
if(0<0||0>=a.length)return A.a(a,0)
s=a[0]
s.toString
A.af(s)
r=s.length
q=A.aa(r,null,!0,t.X)
for(p=t.dM,o=t.jS,n=t.ho,m=t.g_,l=t.dW,k=t.nZ,j=t.bi,i=0;i<r;i=h){h=i+1
if(!(h>=0&&h<a.length))return A.a(a,h)
g=a[h]
switch(s[i]){case"n":f=null
break
case"b":g.toString
A.rn(g)
f=g
break
case"s":g.toString
A.af(g)
f=g
break
case"i":g.toString
g=A.H(A.ro(g))
f=g
break
case"d":g.toString
A.ro(g)
f=g
break
case"F":g.toString
j.a(g)
f=g
break
case"S":g.toString
k.a(g)
f=g
break
case"W":g.toString
l.a(g)
f=g
break
case"D":g.toString
m.a(g)
f=g
break
case"U":g.toString
n.a(g)
f=g
break
case"I":g.toString
o.a(g)
f=g
break
case"o":g.toString
f=new A.ec(A.uK(g))
break
case"m":g.toString
f=A.zF(A.ru(p.a(g)))
break
default:g.toString
f=A.ru(p.a(g))
break}if(!(i<q.length))return A.a(q,i)
q[i]=f}return q},
zF(a){var s,r,q,p,o=t.X
o=A.u(o,o)
for(s=0;r=a.length,s<r;s+=2){q=a[s]
p=s+1
if(!(p<r))return A.a(a,p)
o.m(0,q,a[p])}return o},
ec:function ec(a){this.a=a},
oq:function oq(a){this.a=a},
ff(a,b,c){return A.BF(a,b,c)},
BF(b3,b4,b5){var s=0,r=A.O(t.H),q,p=2,o=[],n=[],m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2
var $async$ff=A.P(function(b6,b7){if(b6===1){o.push(b7)
s=p}for(;;)A:switch(s){case 0:b0=new A.cp(A.bB(b5,"stream",t.K))
p=3
b=t.Z,a=t.C,a0=t.e5,a1=t.W,a2=t.p
case 6:s=8
return A.B(b0.k(),$async$ff)
case 8:if(!b7){s=7
break}m=b0.gl()
a3=m
a3.toString
l=a1.a(a3)
a3=J.F(l,1)
a3.toString
k=a2.a(a3)
a3=J.F(l,2)
a3.toString
j=A.H(a3)
a3=J.F(l,3)
a3.toString
i=A.H(a3)
if(J.j(J.F(l,6),1))a4=new A.hi(k,j,i,0,!1,B.cA,!0)
else{a3=J.F(l,4)
a3.toString
A.H(a3)
a5=J.j(J.F(l,5),1)
h=A.b([],a0)
g=7
for(;;){a6=g
if(typeof a6!=="number"){q=a6.cB()
n=[1]
s=4
break A}if(!(a6<11))break
J.fi(h,a.a(J.F(l,g)))
a6=g
if(typeof a6!=="number"){q=a6.af()
n=[1]
s=4
break A}g=a6+1}a4=new A.hi(k,j,i,a3,a5,h,!1)}f=a4
e=null
d=null
if(J.J(l)===11)a3=null
else{a3=J.F(l,11)
a3.toString
A.H(a3)
a5=J.F(l,12)
a5.toString
A.a1(a5)
a6=J.F(l,13)
a6.toString
A.a1(a6)
a7=J.F(l,14)
a7.toString
A.a1(a7)
a8=J.F(l,15)
a8.toString
b.a(a8)
a9=J.F(l,16)
a9.toString
a9=new A.la(a3,a5,a6,a7,a8,b.a(a9))
a3=a9}c=f.kV(a3)
e=c.a
d=c.b
a3=J.F(l,0)
a5=e
a6=j
if(typeof a6!=="number"){q=a6.af()
n=[1]
s=4
break}a7=i
if(typeof a7!=="number"){q=a7.af()
n=[1]
s=4
break}b1=b4
b2=a3
s=9
return A.B(A.iy(a5,a6+2,a7+2),$async$ff)
case 9:b1.$1([b2,b7,d])
s=6
break
case 7:n.push(5)
s=4
break
case 3:n=[2]
case 4:p=2
s=10
return A.B(b0.ae(),$async$ff)
case 10:s=n.pop()
break
case 5:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$ff,r)},
BJ(b7,b8,b9,c0,c1,c2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2=new A.qI(c0),b3=b8+4,b4=b9+4,b5=b3*b4,b6=new Float32Array(b5)
for(s=0;s<b9;++s)for(r=(s+2)*b3,q=s*b8,p=0;p<b8;++p){o=r+p+2
n=b2.$2(b7,(q+p)*4)
if(!(o>=0&&o<b5))return A.a(b6,o)
b6[o]=n}r=c2.length
if(0>=r)return A.a(c2,0)
m=c2[0]
if(1>=r)return A.a(c2,1)
l=c2[1]
if(2>=r)return A.a(c2,2)
k=c2[2]
if(3>=r)return A.a(c2,3)
j=c2[3]
for(r=b3-2,q=l!=null,o=b4-2,n=m!=null,p=2;p<r;++p){for(i=1;i>=0;--i){h=i*b3+p
if(n)g=b2.$2(m,(i*b8+p-2)*4)
else{g=(i+1)*b3+p
if(!(g>=0&&g<b5))return A.a(b6,g)
g=b6[g]
f=(i+2)*b3+p
if(!(f>=0&&f<b5))return A.a(b6,f)
f=2*g-b6[f]
g=f}if(!(h>=0&&h<b5))return A.a(b6,h)
b6[h]=g}for(i=0;i<2;++i){s=o+i
h=s*b3+p
if(q)g=b2.$2(l,(i*b8+p-2)*4)
else{g=(s-1)*b3+p
if(!(g>=0&&g<b5))return A.a(b6,g)
g=b6[g]
f=(s-2)*b3+p
if(!(f>=0&&f<b5))return A.a(b6,f)
f=2*g-b6[f]
g=f}if(!(h>=0&&h<b5))return A.a(b6,h)
b6[h]=g}}for(q=j!=null,n=k!=null,s=0;s<b4;++s){e=s>=2&&s<o
for(h=s*b3,g=(s-2)*2,i=1;i>=0;--i){f=h+i
if(e&&n)d=b2.$2(k,(g+i)*4)
else{d=f+1
if(!(d>=0&&d<b5))return A.a(b6,d)
d=b6[d]
c=f+2
if(!(c>=0&&c<b5))return A.a(b6,c)
c=2*d-b6[c]
d=c}if(!(f>=0&&f<b5))return A.a(b6,f)
b6[f]=d}for(i=0;i<2;++i){f=h+(r+i)
if(e&&q)d=b2.$2(j,(g+i)*4)
else{d=f-1
if(!(d>=0&&d<b5))return A.a(b6,d)
d=b6[d]
c=f-2
if(!(c>=0&&c<b5))return A.a(b6,c)
c=2*d-b6[c]
d=c}if(!(f>=0&&f<b5))return A.a(b6,f)
b6[f]=d}}r=b8+2
q=b9+2
o=r*q*2
b=new Uint8Array(o)
if(c1<2)a=0.4
else a=c1<4.5?0.35:0.3
a0=b8/Math.pow(2,(c1<15?(c1-15)*a:0)+3+25.2562-c1)
a1=new A.qJ()
for(n=2*b3,a2=0,s=0;s<q;++s)for(h=s*b3,p=0;p<r;++p){a3=h+p
if(!(a3>=0&&a3<b5))return A.a(b6,a3)
a4=b6[a3]
g=a3+1
if(!(g<b5))return A.a(b6,g)
a5=b6[g]
g=a3+2
if(!(g<b5))return A.a(b6,g)
a6=b6[g]
g=a3+b3
if(!(g>=0&&g<b5))return A.a(b6,g)
a7=b6[g]
g+=2
if(!(g<b5))return A.a(b6,g)
a8=b6[g]
a3+=n
if(!(a3>=0&&a3<b5))return A.a(b6,a3)
a9=b6[a3]
g=a3+1
if(!(g<b5))return A.a(b6,g)
b4=b6[g]
a3+=2
if(!(a3<b5))return A.a(b6,a3)
b0=b6[a3]
b1=a2+1
a3=a1.$1((a6+2*a8+b0-(a4+2*a7+a9))*a0)
if(!(a2>=0&&a2<o))return A.a(b,a2)
b[a2]=a3
a2=b1+1
a3=a1.$1((a9+2*b4+b0-(a4+2*a5+a6))*a0)
if(!(b1>=0&&b1<o))return A.a(b,b1)
b[b1]=a3}return b},
Bs(a){var s,r,q,p,o=a.length,n=o*2,m=new Uint8Array(n)
for(s=0,r=0;s<o;s+=2,r+=4){q=a[s]
if(!(r<n))return A.a(m,r)
m[r]=q
q=r+1
p=s+1
if(!(p<o))return A.a(a,p)
p=a[p]
if(!(q<n))return A.a(m,q)
m[q]=p
p=r+3
if(!(p<n))return A.a(m,p)
m[p]=255}return m},
BE(a,b,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=a.length,e=f*2,d=new Uint8Array(e),c=new Float64Array(4)
for(s=a0+2,r=b+2,q=a1.c,p=a1.d-q,o=0,n=0,m=0;m<s;++m){l=new A.qH(Math.cos((q+p*((m-0.5)/a0))*3.141592653589793/180))
for(k=0;k<r;++k){j=o+1
if(!(o>=0&&o<f))return A.a(a,o)
i=l.$1(a[o])
o=j+1
if(!(j>=0&&j<f))return A.a(a,j)
a1.ha(i,l.$1(a[j]),c)
for(h=0;h<4;++h,n=g){g=n+1
i=B.b.M(B.b.E(c[h],0,1)*255)
if(!(n>=0&&n<e))return A.a(d,n)
d[n]=i}}}return d},
hi:function hi(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
qI:function qI(a){this.a=a},
qJ:function qJ(){},
qH:function qH(a){this.a=a},
u8(a,b){var s
if(a!==0)s=Math.atan2(b,-a)
else s=1.5707963267948966*(b>0?1:-1)
return s},
la:function la(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
u6(a,b,c){var s=a.a,r=a.b,q=a.c,p=a.d
return new A.ak(s+(b.a-s)*c,r+(b.b-r)*c,q+(b.c-q)*c,p+(b.d-p)*c)},
u4(a,b,c,d){var s,r,q=new A.l0(),p=new A.l1(),o=(a+16)/116,n=q.$1(o),m=q.$1(o+b/500)
if(typeof m!=="number")return A.ae(m)
s=0.96422*m
q=q.$1(o-c/200)
if(typeof q!=="number")return A.ae(q)
r=0.82521*q
return new A.ak(p.$1(3.1338561*s-1.6168667*n-0.4906146*r),p.$1(-0.9787684*s+1.9161415*n+0.033454*r),p.$1(0.0719453*s-0.2289914*n+1.4052427*r),d)},
aO(a){if(a instanceof A.ak)return a
if(typeof a!="string")return null
return $.xY.be(a,new A.l8(a))},
xX(a){var s,r,q,p,o,n,m,l,k,j=null,i=B.d.bF(a).toLowerCase()
if(B.d.az(i,"#")){s=B.d.aA(i,1)
r=s.length
if(r===3||r===4)s=new A.aT(A.b(s.split(""),t.s),new A.l4(),t.gQ).cp(0)
q=A.xT(s,16)
if(q==null)return j
r=s.length
if(r===6)return new A.ak((B.a.L(q,16)&255)/255,(B.a.L(q,8)&255)/255,(q&255)/255,1)
if(r===8)return new A.ak((B.a.L(q,24)&255)/255,(B.a.L(q,16)&255)/255,(B.a.L(q,8)&255)/255,(q&255)/255)
return j}p=B.d.ba(i,"(")
if(p>0&&B.d.dt(i,")")){r=B.d.dS(B.d.a5(i,p+1,i.length-1),A.cg("[,/\\s]+",!1))
o=A.a2(r).j("aY<1>")
n=A.T(new A.aY(r,new A.l5(),o),o.j("k.E"))
r=new A.l6(n)
o=n.length
if(o<3)return j
m=o>3?r.$2(3,1):1
l=B.d.a5(i,0,p)
if(l==="rgb"||l==="rgba")return new A.ak(r.$2(0,255),r.$2(1,255),r.$2(2,255),m)
if(l==="hsl"||l==="hsla"){if(0>=n.length)return A.a(n,0)
o=n[0]
o=A.a8(A.qM(o,"deg",""))
return A.u5(B.b.N(o==null?0:o,360)/360,r.$2(1,100),r.$2(2,100),m)}return j}k=B.cQ.h(0,i)
if(k==null)return j
return new A.ak((k>>>16&255)/255,(k>>>8&255)/255,(k&255)/255,(k>>>24&255)/255)},
u5(a,b,c,d){var s=c<0.5?c*(1+b):c+b-c*b,r=new A.l7(2*c-s,s)
return new A.ak(r.$1(a+0.3333333333333333),r.$1(a),r.$1(a-0.3333333333333333),d)},
ak:function ak(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
l3:function l3(){},
l2:function l2(){},
l0:function l0(){},
l1:function l1(){},
l8:function l8(a){this.a=a},
l4:function l4(){},
l5:function l5(){},
l6:function l6(a){this.a=a},
l7:function l7(a,b){this.a=a
this.b=b},
vq(a,b){var s=A.z(a)
return s!=null&&isFinite(s)?s:b},
z(a){var s
if(typeof a=="number")s=a
else if(typeof a=="string")s=A.a8(a)
else if(A.V(a))s=a?1:0
else s=null
return s},
aE(a){if(a==null)return""
if(typeof a=="number"&&a===B.b.P(a))return B.a.p(B.b.D(a))
return J.bk(a)},
rW(a){var s,r,q,p
if(a==null)return"null"
if(A.V(a))return"boolean"
if(typeof a=="number")return"number"
if(typeof a=="string")return"string"
if(a instanceof A.ak)return"color"
if(a instanceof A.bt)return"formatted"
if(t.j.b(a)){for(s=J.S(a),r=s.gn(a),q=null;r.k();){p=A.rW(r.gl())
if(q==null)q=p
else if(q!==p){q="value"
break}}r=q==null?"value":q
return"array<"+r+", "+s.gi(a)+">"}return"object"},
vK(a){var s,r=!1
if(a!=null){s=J.az(a)
if(!s.G(a,!1))if(!s.G(a,0))if(!s.G(a,""))r=!(typeof a=="number"&&isNaN(a))}return r},
vi(a,b){var s=new A.oE(a,b)
$.rq.m(0,a,s)
return s},
ax(a){return new A.pY(a)},
vt(a){var s
if(t.j.b(a)){s=J.l(a)
s=s.gK(a)&&B.eU.t(0,s.gq(a))}else s=!1
return s},
t(a){var s
if(t.f.b(a))return a.H("stops")||a.H("property")?A.rv(a):A.ax(a)
if(t.j.b(a)&&A.vt(a)){s=J.S(a)
return A.As(A.af(s.gq(a)),s.a3(a,1))}return A.ax(a)},
vk(a){var s
if(typeof a=="string"&&B.d.t(a,"{"))return A.vb(a)
s=A.t(a)
if(t.f.b(a)&&a.h(0,"property")==null)return new A.pW(s,A.u(t.N,t.v))
return new A.pX(s)},
vb(a){var s,r,q,p,o,n,m,l,k=A.b([],t.G)
for(s=A.cg("\\{([^}]*)\\}",!1).dm(0,a),s=new A.hJ(s.a,s.b,s.c),r=t.s,q=t.lu,p=0;s.k();){o=s.d
n=(o==null?q.a(o):o).b
m=n.index
if(m>p)k.push(B.d.a5(a,p,m))
if(1>=n.length)return A.a(n,1)
l=n[1]
l.toString
k.push(A.b([l],r))
p=m+n[0].length}if(p<a.length)k.push(B.d.aA(a,p))
return new A.oy(k)},
Ar(a){return A.it(new A.oL().$1(a))},
it(a){return new A.oN(A.vk(a))},
oI(a){if(a==null)return new A.oJ()
return new A.oK(A.o5(a))},
o5(a){var s,r,q,p,o,n,m,l,k,j=t.j
if(!j.b(a)||J.d4(a))return A.ax(!J.j(a,!1))
s=J.S(a)
r=s.gq(a)
q=s.a3(a,1)
p=new A.of()
s=J.l(q)
if(s.gK(q))if(typeof s.gq(q)=="string"){o=q.length
n=!0
if(o>=2){if(1>=o)return A.a(q,1)
if(j.b(q[1])){o=J.az(r)
o=o.G(r,"in")||o.G(r,"!in")}else o=n}else o=n
n=o}else n=!1
else n=!1
if("all"===r){j=A.b([],t.V)
for(s=q.length,m=0;m<q.length;q.length===s||(0,A.i)(q),++m)j.push(A.o5(q[m]))
return new A.o6(j)}if("any"===r){j=A.b([],t.V)
for(s=q.length,m=0;m<q.length;q.length===s||(0,A.i)(q),++m)j.push(A.o5(q[m]))
return new A.o7(j)}if("none"===r){j=A.b([],t.V)
for(s=q.length,m=0;m<q.length;q.length===s||(0,A.i)(q),++m)j.push(A.o5(q[m]))
return new A.o8(j)}if("!has"===r)return new A.o9(s.gq(q))
if("!in"===r){l=s.gq(q)
return new A.oa(J.t6(s.a3(q,1)),p,l)}o=!1
if("in"===r)if(n){o=q.length
if(o===2){if(1>=o)return A.a(q,1)
j=!j.b(q[1])}else j=!0}else j=o
else j=o
if(j){l=s.gq(q)
return new A.ob(J.t6(s.a3(q,1)),p,l)}if(("=="===r||"!="===r||"<"===r||"<="===r||">"===r||">="===r)&&n){l=s.gq(q)
if(1>=q.length)return A.a(q,1)
k=q[1]
switch(r){case"==":j=new A.oc(p,l,k)
break
case"!=":j=new A.od(p,l,k)
break
default:j=new A.oe(r,p,l,k)
break}return j}return A.t(a)},
rP(a,b,c,d,e,f,g){if(b.length===0)return A.ax(null)
return new A.ql(a,b,c,e,d,f,g)},
yX(a,b){var s,r,q,p,o,n,m=new A.nR()
for(s=0,r=1,q=0;q<24;++q){p=(s+r)/2
o=a.length
if(0>=o)return A.a(a,0)
n=a[0]
if(2>=o)return A.a(a,2)
n=m.$3(p,n,a[2])
if(typeof n!=="number")return n.cB()
if(n<b)s=p
else r=p}o=a.length
if(1>=o)return A.a(a,1)
n=a[1]
if(3>=o)return A.a(a,3)
return m.$3((s+r)/2,n,a[3])},
rv(a0){var s,r,q,p,o,n,m,l,k,j,i,h,g=a0.h(0,"property"),f=a0.h(0,"type"),e=a0.h(0,"default"),d=a0.h(0,"stops"),c=typeof g=="string",b=c?new A.oi(g):new A.oj(),a=J.az(f)
if(a.G(f,"identity")||!t.j.b(d)||J.d4(d))return new A.ok(b,e)
if(c&&J.t1(d,new A.ol()))return A.z4(a0,d)
s=[]
r=[]
for(q=J.D(d),p=t.j,o=t.f;q.k();){n=q.gl()
if(p.b(n)){m=J.l(n)
m=m.gi(n)<2||o.b(m.gq(n))}else m=!0
if(m)return A.ax(e)
m=J.l(n)
s.push(m.h(n,0))
r.push(m.h(n,1))}if(a.G(f,"categorical")){c=t.X
l=A.k8(c,c)
A.xk(l,s,r)
return new A.om(l,b,e)}k=B.c.a4(r,new A.on())
q=A.b([],t.n)
for(p=s.length,j=0;j<s.length;s.length===p||(0,A.i)(s),++j){i=s[j]
if(typeof i=="number")o=i
else if(typeof i=="string")o=A.a8(i)
else if(A.V(i))o=i?1:0
else o=null
q.push(o==null?0:o)}p=A.b([],t.V)
for(o=r.length,j=0;j<r.length;r.length===o||(0,A.i)(r),++j)p.push(A.ax(r[j]))
if(!a.G(f,"interval"))a=!k&&!a.G(f,"exponential")
else a=!0
if(a)return new A.oo(b,e,r,q)
a=A.z(a0.h(0,"base"))
if(a==null)a=1
h=A.rP(b,q,p,a,null,!1,A.dA(a0.h(0,"colorSpace")))
if(!c)return h
return new A.op(g,h,e)},
z4(a,b){var s,r,q,p,o,n,m,l,k,j,i="colorSpace",h=t.W,g=A.u(t.i,h)
for(h=J.bd(b,h),s=h.$ti,h=new A.ad(h,h.gi(0),s.j("ad<y.E>")),r=t.f,s=s.j("y.E");h.k();){q=h.d
if(q==null)q=s.a(q)
p=J.S(q)
o=p.gq(q)
o.toString
r.a(o)
n=o.h(0,"zoom")
if(typeof n=="number")m=n
else{if(typeof n=="string")n=A.a8(n)
else if(A.V(n))n=n?1:0
else n=null
m=n}if(m==null)m=0
n=g.h(0,m)
if(n==null){n=[]
g.m(0,m,n)}o=o.h(0,"value")
n.push([o,p.gi(q)>1?p.h(q,1):null])}h=g.$ti.j("aC<1>")
l=A.T(new A.aC(g,h),h.j("k.E"))
B.c.bj(l)
if(J.j(a.h(0,"type"),"interval")){h=A.b([],t.V)
for(s=l.length,r=t.X,k=0;k<l.length;l.length===s||(0,A.i)(l),++k){j=l[k]
q=A.k8(r,r)
q.v(0,a)
q.m(0,"stops",g.h(0,j))
h.push(A.rv(q))}return new A.nZ(l,h)}h=A.b([],t.V)
for(s=l.length,r=t.X,k=0;k<l.length;l.length===s||(0,A.i)(l),++k){j=l[k]
h.push(A.rv(A.h4(["type",a.h(0,"type"),"property",a.h(0,"property"),"default",a.h(0,"default"),"colorSpace",a.h(0,i),"stops",g.h(0,j)],r,r)))}s=A.z(a.h(0,"base"))
if(s==null)s=1
return A.rP(new A.o_(),l,h,s,null,!1,A.dA(a.h(0,i)))},
x:function x(a,b){var _=this
_.a=0
_.b=a
_.c=""
_.e=b
_.w=_.f=null},
oE:function oE(a,b){this.a=a
this.b=b},
pY:function pY(a){this.a=a},
pW:function pW(a,b){this.a=a
this.b=b},
pX:function pX(a){this.a=a},
oy:function oy(a){this.a=a},
oL:function oL(){},
oM:function oM(){},
oN:function oN(a){this.a=a},
oJ:function oJ(){},
oK:function oK(a){this.a=a},
of:function of(){},
o6:function o6(a){this.a=a},
o7:function o7(a){this.a=a},
o8:function o8(a){this.a=a},
o9:function o9(a){this.a=a},
oa:function oa(a,b,c){this.a=a
this.b=b
this.c=c},
ob:function ob(a,b,c){this.a=a
this.b=b
this.c=c},
oc:function oc(a,b,c){this.a=a
this.b=b
this.c=c},
od:function od(a,b,c){this.a=a
this.b=b
this.c=c},
oe:function oe(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
ql:function ql(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
nR:function nR(){},
oi:function oi(a){this.a=a},
oj:function oj(){},
ok:function ok(a,b){this.a=a
this.b=b},
ol:function ol(){},
om:function om(a,b,c){this.a=a
this.b=b
this.c=c},
on:function on(){},
oh:function oh(){},
oo:function oo(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
op:function op(a,b,c){this.a=a
this.b=b
this.c=c},
nZ:function nZ(a,b){this.a=a
this.b=b},
o_:function o_(){},
ve(a){return A.aQ(A.kB(new A.ap(a),new A.oC(),t.L.j("k.E"),t.S),0,null)},
rM(a,b,c){var s,r
if(typeof b=="number"&&typeof c=="number")s=B.b.a1(b,c)
else if(typeof b=="string"&&typeof c=="string")s=B.d.a1(b,c)
else return!1
switch(a){case"<":r=s<0
break
case"<=":r=s<=0
break
case">":r=s>0
break
default:r=s>=0
break}return r},
As(d5,d6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9,d0,d1=null,d2=new A.oR(d6),d3=new A.oQ(d6),d4=new A.pU(d2)
if("literal"===d5){s=J.l(d6)
return A.ax(s.gC(d6)?d1:s.gq(d6))}if("get"===d5){s=J.l(d6)
r=s.gC(d6)?d1:s.gq(d6)
if(d6.length>1){q=d2.$1(0)
return new A.oS(d2.$1(1),q)}if(typeof r=="string")return new A.oT(r)
return new A.oU(d2.$1(0))}if("has"===d5){s=J.l(d6)
r=s.gC(d6)?d1:s.gq(d6)
if(d6.length>1){q=d2.$1(0)
return new A.p4(d2.$1(1),q)}return new A.pf(r)}if("!has"===d5){s=J.l(d6)
return new A.pq(s.gC(d6)?d1:s.gq(d6))}if("properties"===d5)return new A.pB()
if("id"===d5)return new A.pM()
if("accumulated"===d5)return new A.pQ()
if("feature-state"===d5){s=J.l(d6)
r=s.gC(d6)?d1:s.gq(d6)
if(typeof r=="string")return new A.pR(r)
return new A.pS(d2.$1(0))}if("$transition"===d5){p=d2.$1(0)
o=d2.$1(1)
n=A.z(A.r_(d6,2))
if(n==null)n=0
m=A.z(A.r_(d6,3))
if(m==null)m=0
l=A.z(A.r_(d6,4))
return new A.oV(m,n,l==null?0:l,o,p)}if("$images"===d5)return new A.oW(d3.$0())
if("semiliteral"===d5){s=J.l(d6)
k=s.gC(d6)?d1:s.gq(d6)
if(!t.j.b(k))return A.ax(k)
s=A.b([],t.V)
for(j=J.D(k);j.k();)s.push(A.t(j.gl()))
return new A.oX(s)}if("let"===d5){i=A.u(t.N,t.v)
for(s=J.l(d6),h=0;g=h+2,g<d6.length;h=g){if(!(h>=0&&h<d6.length))return A.a(d6,h)
j=A.r(d6[h])
f=h+1
if(!(f>=0&&f<d6.length))return A.a(d6,f)
i.m(0,j,A.t(d6[f]))}$.fb.push(i)
try{s=s.gC(d6)?A.ax(d1):A.t(s.gF(d6))
return s}finally{if(0>=$.fb.length)return A.a($.fb,-1)
$.fb.pop()}}if("var"===d5){for(s=A.a2($.fb).j("as<1>"),j=new A.as($.fb,s),j=new A.ad(j,j.gi(0),s.j("ad<a0.E>")),f=J.l(d6),s=s.j("a0.E");j.k();){e=j.d
if(e==null)e=s.a(e)
d=e.h(0,f.gC(d6)?"":A.r(f.gq(d6)))
if(d!=null)return d}return A.ax(d1)}if("heatmap-density"===d5||"line-progress"===d5)return new A.oY()
if("image"===d5)return d2.$1(0)
if("is-supported-script"===d5)return A.ax(!0)
if("resolved-locale"===d5)return new A.oZ(d2.$1(0))
if("within"===d5){s=J.l(d6)
c=A.tW(s.gC(d6)?d1:s.gq(d6))
if(c==null)return A.ax(!1)
s=[d5]
B.c.v(s,d6)
return A.vi("$geometry:"+B.p.aL(s,d1),new A.p_(c))}if("distance"===d5){s=J.l(d6)
c=A.tW(s.gC(d6)?d1:s.gq(d6))
if(c==null)return A.ax(d1)
s=[d5]
B.c.v(s,d6)
return A.vi("$geometry:"+B.p.aL(s,d1),new A.p0(c))}if("typeof"===d5)return new A.p1(d2.$1(0))
if("to-rgba"===d5)return new A.p2(d2.$1(0))
if("slice"===d5){b=d2.$1(0)
p=d2.$1(1)
return new A.p3(b,p,d6.length>2?d2.$1(2):d1)}if("index-of"===d5){a=d2.$1(0)
a0=d2.$1(1)
return new A.p5(a0,a,d6.length>2?d2.$1(2):d1)}if("sin"===d5)return d4.$1(A.Bm())
if("cos"===d5)return d4.$1(A.Bk())
if("tan"===d5)return d4.$1(A.Bo())
if("asin"===d5)return d4.$1(A.Bi())
if("acos"===d5)return d4.$1(A.Bh())
if("atan"===d5)return d4.$1(A.Bj())
if("zoom"===d5)return new A.p6()
if("geometry-type"===d5)return new A.p7()
if("!"===d5)return new A.p8(d2.$1(0))
a1="=="===d5
a2=d1
a3=d1
a4=!1
a5=d1
a6=!1
a7=d1
a8=!1
s=!0
if(!a1){a9="!="===d5
b0=!a9
if(b0){a2="<"===d5
a4=!a2
if(a4){a3="<="===d5
a6=!a3
if(a6){a5=">"===d5
a8=!a5
if(a8){a7=">="===d5
s=a7}}}}}else{a9=d1
b0=!1}if(s&&d6.length>2)return new A.p9(d2.$1(0),d2.$1(1),d2.$1(2),d5)
if("collator"===d5){s=J.l(d6)
if(s.gK(d6)&&t.f.b(s.gq(d6))){s=s.gq(d6)
s.toString
t.f.a(s)
b1=s}else b1=B.X
return new A.pa(A.t(b1.h(0,"case-sensitive")),A.t(b1.h(0,"diacritic-sensitive")),A.t(b1.h(0,"locale")))}if(a1)return new A.pb(d2.$1(0),d2.$1(1))
if(a9)return new A.pc(d2.$1(0),d2.$1(1))
s=!0
if(!(b0?a2:"<"===d5))if(!(a4?a3:"<="===d5))if(!(a6?a5:">"===d5))s=a8?a7:">="===d5
if(s)return new A.pd(d5,d2.$1(0),d2.$1(1))
if("all"===d5)return new A.pe(d3.$0())
if("any"===d5)return new A.pg(d3.$0())
if("none"===d5)return new A.ph(d3.$0())
if("case"===d5)return new A.pi(d3.$0())
if("match"===d5){b=d2.$1(0)
b2=A.u(t.X,t.v)
for(s=t.j,h=1;j=h+1,j<d6.length;h+=2){if(!(j>=0&&j<d6.length))return A.a(d6,j)
b3=A.t(d6[j])
if(!(h>=0&&h<d6.length))return A.a(d6,h)
b4=d6[h]
j=J.D(s.b(b4)?b4:[b4])
while(j.k())b2.m(0,j.gl(),b3)}if(h<d6.length){if(!(h>=0&&h<d6.length))return A.a(d6,h)
b5=A.t(d6[h])}else b5=A.ax(d1)
return new A.pj(b2,b,b5)}if("coalesce"===d5)return new A.pk(d3.$0())
if("step"===d5){b=d2.$1(0)
b6=d2.$1(1)
b7=A.b([],t.n)
b8=A.b([],t.V)
for(h=2;s=h+1,s<d6.length;h+=2){if(!(h>=0&&h<d6.length))return A.a(d6,h)
j=d6[h]
if(!(typeof j=="number"))if(typeof j=="string")j=A.a8(j)
else if(A.V(j))j=j?1:0
else j=d1
b7.push(j==null?0:j)
if(!(s>=0&&s<d6.length))return A.a(d6,s)
b8.push(A.t(d6[s]))}return new A.pl(b,b6,b7,b8)}if("interpolate"===d5||"interpolate-hcl"===d5||"interpolate-lab"===d5){s=J.l(d6)
if(s.gK(d6)&&t.j.b(s.gq(d6))){s=s.gq(d6)
s.toString
t.j.a(s)
b9=s}else b9=B.as
s=t.n
b7=A.b([],s)
b8=A.b([],t.V)
for(h=2;j=h+1,j<d6.length;h+=2){if(!(h>=0&&h<d6.length))return A.a(d6,h)
f=d6[h]
if(!(typeof f=="number"))if(typeof f=="string")f=A.a8(f)
else if(A.V(f))f=f?1:0
else f=d1
b7.push(f==null?0:f)
if(!(j>=0&&j<d6.length))return A.a(d6,j)
b8.push(A.t(d6[j]))}j=d2.$1(1)
switch(d5){case"interpolate-hcl":f="hcl"
break
case"interpolate-lab":f="lab"
break
default:f=d1
break}e=J.S(b9)
if(J.j(e.gq(b9),"exponential")&&e.gi(b9)>1){c0=A.z(e.h(b9,1))
if(c0==null)c0=1}else c0=1
c1=J.j(e.gq(b9),"geometric")
if(J.j(e.gq(b9),"cubic-bezier")&&e.gi(b9)>4){s=A.b([],s)
for(h=1;h<5;++h){c2=e.h(b9,h)
if(!(typeof c2=="number"))if(typeof c2=="string")c2=A.a8(c2)
else if(A.V(c2))c2=c2?1:0
else c2=d1
s.push(c2==null?0:c2)}}else s=d1
return A.rP(j,b7,b8,c0,s,c1,f)}if("to-string"===d5)return new A.pm(d2.$1(0))
if("number-format"===d5){c3=d2.$1(0)
if(d6.length>1){if(1<0||1>=d6.length)return A.a(d6,1)
s=t.f.b(d6[1])}else s=!1
if(s){if(1<0||1>=d6.length)return A.a(d6,1)
b1=t.f.a(d6[1])}else b1=B.X
return new A.pn(c3,A.t(b1.h(0,"min-fraction-digits")),A.t(b1.h(0,"max-fraction-digits")))}if("split"===d5)return new A.po(d2.$1(0),d2.$1(1))
if("join"===d5)return new A.pp(d2.$1(0),d2.$1(1))
if("hsl"===d5||"hsla"===d5)return new A.pr(d3.$0())
if("to-number"===d5)return new A.ps(d3.$0())
if("number"===d5||"string"===d5||"boolean"===d5||"object"===d5)return new A.pt(d3.$0(),d5)
if("to-boolean"===d5)return new A.pu(d2.$1(0))
if("to-color"===d5)return new A.pv(d3.$0())
if("array"===d5){s=J.l(d6)
if(d6.length>1&&typeof s.gq(d6)=="string"){j=s.gq(d6)
j.toString
A.af(j)
c4=j}else c4=d1
if(d6.length>2){if(1<0||1>=d6.length)return A.a(d6,1)
j=A.z(d6[1])
c5=j==null?d1:B.b.D(j)}else c5=d1
return new A.pw(s.gC(d6)?A.ax(d1):A.t(s.gF(d6)),c5,c4)}if("format"===d5){c6=A.b([],t.hc)
for(s=d6.length,j=t.j,f=t.f,e=t.N,c0=t.v,c7=0;c7<d6.length;d6.length===s||(0,A.i)(d6),++c7){c3=d6[c7]
if(f.b(c3)){c1=c6.length
if(c1===0)continue
if(0>=c1)return A.a(c6,-1)
c8=c6.pop()
c1=A.u(e,c0)
for(c2=c3.ga6(),c2=c2.gn(c2);c2.k();){c9=c2.gl()
q=c9.a
k=c9.b
c1.m(0,A.r(q),A.t(k))}c6.push(new A.Q(c8.a,c1,c8.c))}else{c1=A.t(c3)
if(j.b(c3)){c2=J.l(c3)
c2=c2.gK(c3)&&J.j(c2.gq(c3),"image")}else c2=!1
c6.push(new A.Q(c1,B.cP,c2))}}return new A.px(c6)}if("concat"===d5){s=A.b([],t.V)
for(j=d6.length,f=t.f,c7=0;c7<d6.length;d6.length===j||(0,A.i)(d6),++c7){c3=d6[c7]
if(!f.b(c3))s.push(A.t(c3))}return new A.py(s)}if("upcase"===d5)return new A.pz(d2.$1(0))
if("downcase"===d5)return new A.pA(d2.$1(0))
if("+"===d5||"*"===d5||"min"===d5||"max"===d5)return new A.pC(d5,d3.$0())
if("-"===d5||"/"===d5||"%"===d5||"^"===d5){c3=d2.$1(0)
if(d6.length===1)return d4.$1(new A.pD())
return new A.pE(c3,d2.$1(1),d5)}if("round"===d5)return d4.$1(new A.pF())
if("floor"===d5)return d4.$1(new A.pG())
if("ceil"===d5)return d4.$1(new A.pH())
if("abs"===d5)return d4.$1(new A.pI())
if("sqrt"===d5)return d4.$1(A.Bn())
if("ln"===d5)return d4.$1(A.Bl())
if("log10"===d5)return d4.$1(new A.pJ())
if("log2"===d5)return d4.$1(new A.pK())
if("e"===d5)return A.ax(2.718281828459045)
if("pi"===d5)return A.ax(3.141592653589793)
if("ln2"===d5)return A.ax(0.6931471805599453)
if("length"===d5)return new A.pL(d2.$1(0))
if("in"===d5){a=d2.$1(0)
return new A.pN(d2.$1(1),a)}if("at"===d5){d0=d2.$1(0)
return new A.pO(d2.$1(1),d0)}if("rgb"===d5||"rgba"===d5)return new A.pP(d3.$0())
return A.ax(d1)},
zh(a,b,c){var s,r,q,p,o,n,m,l,k,j
if(!isFinite(a)){if(isNaN(a))s="NaN"
else s=a<0?"-\u221e":"\u221e"
return s}s=Math.abs(a)
r=B.b.p(s)
q=B.d.ba(r,".")
p=!B.d.t(r,"e")&&r.length-q-1<=c?r:B.b.l6(s,Math.min(c,20))
if(B.d.t(p,".")){s=B.d.ba(p,".")
o=new A.f(B.d.a5(p,0,s),B.d.aA(p,s+1))}else o=new A.f(p,"")
n=o.a
m=o.b
for(;;){s=m.length
if(!(s>b&&B.d.dt(m,"0")))break
m=B.d.a5(m,0,s-1)}m=B.d.kH(m,b,"0")
l=new A.bx("")
for(s=n.length,k=0,j="";k<s;++k){if(k>0&&B.a.N(s-k,3)===0)j=l.a=j+","
j+=n[k]
l.a=j}p=m.length===0?l.p(0):l.p(0)+"."+m
return a<0&&B.d.t(p,A.cg("[1-9]",!1))?"-"+p:p},
z9(a){var s,r
if(a<=0)return 0
if(a>=1)return 1
s=a*a
r=s*a
return 4*(a<0.5?r:3*(a-s)+r-0.75)},
uL(a,b,c){var s,r,q,p,o,n
if(typeof a=="number"&&typeof b=="number")return a+(b-a)*c
s=t.j
if(s.b(a)&&s.b(b)&&J.J(a)===J.J(b)){s=[]
for(r=J.l(a),q=J.l(b),p=0;p<r.gi(a);++p)s.push(A.uL(r.h(a,p),q.h(b,p),c))
return s}o=A.aO(a)
n=A.aO(b)
if(o!=null&&n!=null)return A.u6(o,n,c)
return c<1?a:b},
uN(a){var s,r,q,p,o
if(t.j.b(a)){s=J.l(a)
s=(s.gi(a)===3||s.gi(a)===4)&&s.a4(a,new A.nX())}else s=!1
if(s){s=A.b([],t.n)
for(r=J.D(a);r.k();)s.push(A.a1(r.gl()))
if(A.aX(s,0,A.bB(3,"count",t.S),t.i).aa(0,new A.nY()))return null
r=s.length
q=r>3?s[3]:1
if(q<0||q>1)return null
if(0>=r)return A.a(s,0)
p=s[0]
if(1>=r)return A.a(s,1)
o=s[1]
if(2>=r)return A.a(s,2)
return new A.ak(p/255,o/255,s[2]/255,q)}return A.aO(a)},
cT:function cT(a,b,c){this.a=a
this.b=b
this.c=c},
oC:function oC(){},
oR:function oR(a){this.a=a},
oQ:function oQ(a){this.a=a},
pU:function pU(a){this.a=a},
pV:function pV(a,b){this.a=a
this.b=b},
oS:function oS(a,b){this.a=a
this.b=b},
oT:function oT(a){this.a=a},
oU:function oU(a){this.a=a},
p4:function p4(a,b){this.a=a
this.b=b},
pf:function pf(a){this.a=a},
pq:function pq(a){this.a=a},
pB:function pB(){},
pM:function pM(){},
pQ:function pQ(){},
pR:function pR(a){this.a=a},
pS:function pS(a){this.a=a},
oV:function oV(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
oW:function oW(a){this.a=a},
oP:function oP(){},
oX:function oX(a){this.a=a},
oY:function oY(){},
oZ:function oZ(a){this.a=a},
p_:function p_(a){this.a=a},
p0:function p0(a){this.a=a},
p1:function p1(a){this.a=a},
p2:function p2(a){this.a=a},
p3:function p3(a,b,c){this.a=a
this.b=b
this.c=c},
pT:function pT(a){this.a=a},
p5:function p5(a,b,c){this.a=a
this.b=b
this.c=c},
p6:function p6(){},
p7:function p7(){},
p8:function p8(a){this.a=a},
p9:function p9(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
pa:function pa(a,b,c){this.a=a
this.b=b
this.c=c},
pb:function pb(a,b){this.a=a
this.b=b},
pc:function pc(a,b){this.a=a
this.b=b},
pd:function pd(a,b,c){this.a=a
this.b=b
this.c=c},
pe:function pe(a){this.a=a},
pg:function pg(a){this.a=a},
ph:function ph(a){this.a=a},
pi:function pi(a){this.a=a},
pj:function pj(a,b,c){this.a=a
this.b=b
this.c=c},
pk:function pk(a){this.a=a},
pl:function pl(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
pm:function pm(a){this.a=a},
pn:function pn(a,b,c){this.a=a
this.b=b
this.c=c},
po:function po(a,b){this.a=a
this.b=b},
pp:function pp(a,b){this.a=a
this.b=b},
pr:function pr(a){this.a=a},
ps:function ps(a){this.a=a},
pt:function pt(a,b){this.a=a
this.b=b},
pu:function pu(a){this.a=a},
pv:function pv(a){this.a=a},
pw:function pw(a,b,c){this.a=a
this.b=b
this.c=c},
oO:function oO(a){this.a=a},
px:function px(a){this.a=a},
py:function py(a){this.a=a},
pz:function pz(a){this.a=a},
pA:function pA(a){this.a=a},
pC:function pC(a,b){this.a=a
this.b=b},
pD:function pD(){},
pE:function pE(a,b,c){this.a=a
this.b=b
this.c=c},
pF:function pF(){},
pG:function pG(){},
pH:function pH(){},
pI:function pI(){},
pJ:function pJ(){},
pK:function pK(){},
pL:function pL(a){this.a=a},
pN:function pN(a,b){this.a=a
this.b=b},
pO:function pO(a,b){this.a=a
this.b=b},
pP:function pP(a){this.a=a},
nX:function nX(){},
nY:function nY(){},
B8(a){var s,r,q,p,o,n,m,l,k
if(!(a instanceof A.bt))return new A.f(A.iA(J.bk(a==null?"":a)),null)
s=a.a
if(B.c.a4(s,new A.qo()))return new A.f(A.iA(a.p(0)),null)
for(r=0,q="";p=s.length,r<p;++r){o=s[r].b
if(r===0)o=B.d.l7(o)
if(r===s.length-1)o=B.d.l8(o)
q=q+A.G(57344)+A.G(57600+r)
if(!(r<s.length))return A.a(s,r)
q=s[r].a==null?q+o:q+A.G(57599)}n=[]
for(m=0;m<s.length;s.length===p||(0,A.i)(s),++m){l=s[m]
k=l.e
k=k==null?null:(B.b.M(B.b.E(k.d,0,1)*255)<<24|B.b.M(B.b.E(k.a,0,1)*255)<<16|B.b.M(B.b.E(k.b,0,1)*255)<<8|B.b.M(B.b.E(k.c,0,1)*255))>>>0
n.push([l.c,l.d,k,l.f,l.a])}return new A.f(q.charCodeAt(0)==0?q:q,n)},
qu(a){var s,r,q,p
if(!B.d.t(a,A.G(57344)))return a
s=new A.bx("")
r=A.T(new A.ap(a),t.L.j("k.E"))
for(q=0;q<r.length;++q){p=r[q]
if(p===57344){++q
continue}if(p===57599)continue
p=A.G(p)
s.a+=p}p=s.a
return p.charCodeAt(0)==0?p:p},
iA(a){var s,r,q,p
if(!B.d.t(a,"\n"))return B.d.bF(a)
s=A.b([],t.s)
for(r=a.split("\n"),q=r.length,p=0;p<q;++p)s.push(B.d.bF(r[p]))
return B.c.a4(s,new A.qQ())?"":B.c.aj(s,"\n")},
c9:function c9(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
bt:function bt(a){this.a=a},
jk:function jk(){},
qo:function qo(){},
qQ:function qQ(){},
xl(a){var s,r,q,p,o,n,m,l="vmap:look",k={},j=t.f
if(!j.b(a)||!j.b(a.h(0,l)))return null
s=a.h(0,l)
s.toString
j.a(s)
k.a=!0
r=new A.ks(k)
q=new A.kr(s,r)
p=new A.kt(s,r)
o=new A.ku(s,r)
q.$1("sun")
q.$1("sky")
q.$1("bounce")
q.$1("tint")
if(A.aO(s.h(0,"shade"))==null)r.$1$1(B.b3,t.cq)
q.$1("window")
p.$1("shadow")
p.$1("occlusion")
p.$1("windows")
p.$1("haze")
j=p.$1("haze-from")
n=p.$1("haze-to")
J.j(s.h(0,"thin-rim"),!0)
A:{if(typeof s.h(0,"buildings")=="string")break A
r.$1$1("",t.N)
break A}o.$1("building-zooms")
o.$1("building-pitches")
o.$1("hill-pitches")
m=new A.kq(j,n)
return k.a&&j<n?m:null},
kq:function kq(a,b){this.z=a
this.Q=b},
ks:function ks(a){this.a=a},
kr:function kr(a,b){this.a=a
this.b=b},
kt:function kt(a,b){this.a=a
this.b=b},
ku:function ku(a,b){this.a=a
this.b=b},
tW(a){var s=A.b([],t.n),r=A.b([],t.b),q=A.b([],t.ot),p=new A.hc(s,r,q)
p.d6(a)
return s.length===0&&r.length===0&&q.length===0?null:p},
kN(a){var s,r,q,p=t.n,o=A.b([],p),n=t.j
if(n.b(a))for(s=J.D(a);s.k();){r=s.gl()
if(n.b(r)){q=J.l(r)
q=q.gi(r)>=2&&typeof q.h(r,0)=="number"&&typeof q.h(r,1)=="number"}else q=!1
if(q){q=J.l(r)
B.c.v(o,A.b([A.a1(q.h(r,0)),A.a1(q.h(r,1))],p))}}return o},
xE(a,b,c,d,e,f,g,h){var s=new A.kM(),r=s.$6(e,f,g,h,a,b),q=s.$6(e,f,g,h,c,d),p=s.$6(a,b,c,d,e,f),o=s.$6(a,b,c,d,g,h)
return r*q<0&&p*o<0},
tV(a,b,c){var s,r,q,p,o,n,m,l,k
for(s=J.l(c),r=s.gi(c)-2,q=!1,p=0;p<s.gi(c);o=p+2,r=p,p=o){n=s.h(c,p)
m=s.h(c,p+1)
l=s.h(c,r)
k=s.h(c,r+1)
if(m>b!==k>b&&a<(l-n)*(b-m)/(k-m)+n)q=!q}return q},
xD(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=J.l(a)
if(e.gi(a)<2||J.J(b)<2)return 1/0
s=e.gi(a)<4?1:e.gi(a)-2
r=J.l(b)
q=r.gi(b)<4?1:r.gi(b)-2
for(p=1/0,o=0;o<s;o+=2){n=e.h(a,o)*c
m=e.h(a,o+1)
l=e.gi(a)<4?n:e.h(a,o+2)*c
k=e.gi(a)<4?m:e.h(a,o+3)
for(j=0;j<q;j+=2){i=r.h(b,j)*c
h=r.h(b,j+1)
g=r.gi(b)<4?i:r.h(b,j+2)*c
f=A.xF(n,m,l,k,i,h,g,r.gi(b)<4?h:r.h(b,j+3))
if(f<p)p=f}}return p},
xF(a,b,c,d,e,f,g,h){var s=new A.kO(),r=s.$6(e,f,g,h,a,b),q=s.$6(e,f,g,h,c,d),p=s.$6(a,b,c,d,e,f),o=s.$6(a,b,c,d,g,h)
if(!(r>0&&q<0))s=r<0&&q>0
else s=!0
if(s)if(!(p>0&&o<0))s=p<0&&o>0
else s=!0
else s=!1
if(s)return 0
return Math.min(Math.min(A.hd(a,b,e,f,g,h),A.hd(c,d,e,f,g,h)),Math.min(A.hd(e,f,a,b,c,d),A.hd(g,h,a,b,c,d)))},
hd(a,b,c,d,e,f){var s=e-c,r=f-d,q=s*s+r*r,p=q===0?0:B.b.E(((a-c)*s+(b-d)*r)/q,0,1),o=a-c-s*p,n=b-d-r*p
return Math.sqrt(o*o+n*n)},
hc:function hc(a,b,c){this.a=a
this.b=b
this.c=c},
kQ:function kQ(){},
kM:function kM(){},
kP:function kP(a,b){this.a=a
this.b=b},
kO:function kO(){},
wE(a){var s,r,q,p
switch(a.h(0,"encoding")){case"terrarium":s=B.bn
break
case"custom":s=A.z(a.h(0,"redFactor"))
if(s==null)s=1
r=A.z(a.h(0,"greenFactor"))
if(r==null)r=1
q=A.z(a.h(0,"blueFactor"))
if(q==null)q=1
p=A.z(a.h(0,"baseShift"))
s=new A.dP(s,r,q,p==null?0:p)
break
default:s=B.bm
break}return s},
bv:function bv(){},
fV:function fV(){},
hw:function hw(){},
hb:function hb(){},
fU:function fU(){},
dP:function dP(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
fA:function fA(){},
ho:function ho(){},
uc(a,b,c){var s,r,q=A.b([],t.jA),p=A.b([],t.kv),o=A.b([],t.jQ),n=A.b([],t.n_),m=t.S,l=a.h(0,"sources")
l=t.f.b(l)?l:B.X
s=A.r(c)
if(A.ud(a.h(0,"projection")).a.length!==0)s+=" globe"
r=t.N
return new A.ll(a,c,l,q,A.u(t.X,t.aV),new A.mb(b,A.b([],t.o_),A.b([],t.o9),A.b([],t.j8),A.b([],t.nu),new A.bx(s),A.u(r,m),A.u(r,t.dK)),p,o,n,A.u(m,t.v))},
ll:function ll(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.c=b
_.d=c
_.e=d
_.f=e
_.r=f
_.w=g
_.x=h
_.y=i
_.z=j
_.Q=-1
_.as=null},
lo:function lo(a,b){this.a=a
this.b=b},
ln:function ln(a,b){this.a=a
this.b=b},
lm:function lm(a,b,c){this.a=a
this.b=b
this.c=c},
wV(a){var s,r,q,p,o=t.f.b(a)?a:B.b_,n=new A.x(B.f,B.f),m=o.h(0,"position"),l=A.t(m==null?A.b([1.15,210,30],t.g2):m).$1(n)
m=o.h(0,"intensity")
m=A.z(A.t(m==null?0.5:m).$1(n))
if(m==null)m=0.5
s=o.h(0,"color")
A.aO(A.t(s==null?"#ffffff":s).$1(n))
if(t.j.b(l)&&J.J(l)===3){s=A.b([],t.n)
for(r=J.D(l);r.k();){q=r.gl()
if(typeof q=="number")p=q
else if(typeof q=="string")p=A.a8(q)
else if(A.V(q))p=q?1:0
else p=null
s.push(p==null?0:p)}}J.j(o.h(0,"anchor"),"map")
return new A.jf(m)},
dV:function dV(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
jf:function jf(a){this.a=a},
fN:function fN(a){this.b=a},
ya(a){var s
A:{s=!0
if("symbol"===a||"heatmap"===a||"circle"===a||"line"===a)break A
if("fill"===a||"fill-extrusion"===a)break A
s=!1
break A}return s},
mb:function mb(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
mj:function mj(a){this.a=a},
mi:function mi(a){this.a=a},
md:function md(a){this.a=a},
mg:function mg(a,b){this.a=a
this.b=b},
me:function me(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
mf:function mf(){},
mc:function mc(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o},
mh:function mh(a,b){this.a=a
this.b=b},
td(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r){return new A.bm(i,q,a,b,c,d,e,g,o,n,h,l,j,k,m,p,f,r)},
tO(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s,a0,a1,a2){return new A.bN(a2,r,o,d,f,j,q,l,b,n,m)},
x7(a,b,c){var s,r,q,p,o=a==null?B.cJ:a,n=t.n,m=A.b([],n)
if(t.j.b(o)){s=J.l(o)
s=s.gi(o)>4&&J.j(s.h(o,0),"interpolate")&&A.iu(s.h(o,1),B.as)&&A.iu(s.h(o,2),B.aY)}else s=!1
if(s)for(s=J.l(o),r=3;r+1<s.gi(o);r+=2){q=s.h(o,r)
if(!(typeof q=="number"))if(typeof q=="string"){p=A.a8(q)
q=p}else{if(A.V(q))p=q?1:0
else p=null
q=p}if(q!=null)m.push(B.b.E(q,0,1))}if(m.length<2){B.c.S(m)
n=A.b([],n)
for(r=0;r<=8;++r)n.push(r/8)
B.c.v(m,n)}A.t(o)
return new A.jR()},
ud(a){var s=A.y3(t.f.b(a)?a.h(0,"type"):null)
return s==null||s.length===0||B.c.a4(s,new A.lq())?B.eY:new A.hl(s)},
lp(a){var s
if(typeof a!="string")return null
switch(a){case"mercator":s=0
break
case"vertical-perspective":s=1
break
default:s=null
break}return s},
y3(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=null,d=J.az(a)
if(d.G(a,"globe"))return B.cq
s=A.lp(a)
if(s!=null)return A.b([new A.f(0,s)],t.I)
r=t.j
q=r.b(a)
p=!1
if(q)if(d.gi(a)>=3)if("interpolate"===d.h(a,0)){o=d.h(a,2)
if(r.b(o)){t.W.a(o)
n=J.l(o)
if(n.gi(o)===1)p="zoom"===n.h(o,0)}}if(p){m=d.a3(a,3)
l=A.b([],t.I)
for(k=0;d=k+1,r=m.length,d<r;k+=2){if(!(k<r))return A.a(m,k)
j=m[k]
i=A.lp(m[d])
if(typeof j!="number"||i==null)return e
l.push(new A.f(j,i))}return l}p=!1
if(q)if(d.gi(a)>=3)if("step"===d.h(a,0)){h=d.h(a,1)
if(r.b(h)){t.W.a(h)
r=J.l(h)
if(r.gi(h)===1)r="zoom"===r.h(h,0)
else r=p}else r=p}else r=p
else r=p
else r=p
if(r){g=d.h(a,2)
m=d.a3(a,3)
f=A.lp(g)
if(f==null)return e
l=A.b([new A.f(-1/0,f)],t.I)
for(k=0;d=k+1,r=m.length,d<r;k+=2){if(!(k<r))return A.a(m,k)
j=m[k]
i=A.lp(m[d])
if(typeof j!="number"||i==null)return e
l.push(new A.f(j-1e-9,B.c.gF(l).b))
l.push(new A.f(j,i))}return l}return e},
AM(a){var s,r
A:{s=!1
if(typeof a=="number"){if(isFinite(a))s=a===(a<0?Math.ceil(a):Math.floor(a))
r=a}else r=null
if(s){s=B.a.p(J.t4(r))
break A}s=A.r(a)
break A}return s},
AD(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="ref",d=a.h(0,"layers")
if(!t.j.b(d)||!J.iC(d,new A.q3()))return a
s=t.f
r=A.u(t.z,s)
for(q=J.S(d),p=q.gn(d);p.k();){o=p.gl()
if(s.b(o))r.m(0,o.h(0,"id"),o)}p=t.N
n=t.X
m=A.r4(a,p,n)
l=[]
for(q=q.gn(d);q.k();){o=q.gl()
if(s.b(o)&&o.h(0,e)!=null&&s.b(r.h(0,o.h(0,e)))){k=A.u(p,n)
for(j=o.ga6(),j=j.gn(j);j.k();){i=j.gl()
h=i.a
if(!J.j(h,e))k.m(0,A.r(h),i.b)}for(g=0;g<7;++g){f=B.cD[g]
j=r.h(0,o.h(0,e))
if((j==null?s.a(j):j).H(f)){j=r.h(0,o.h(0,e))
k.m(0,f,(j==null?s.a(j):j).h(0,f))}}l.push(k)}else l.push(o)}m.m(0,"layers",l)
return m},
d5:function d5(a,b){this.a=a
this.b=b},
bm:function bm(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o
_.ay=p
_.ch=q
_.CW=r
_.cx=30
_.cy=0},
dN:function dN(a,b){this.a=a
this.b=b},
b3:function b3(){},
h6:function h6(){},
br:function br(a,b,c,d,e,f,g){var _=this
_.cx=a
_.db=b
_.dx=c
_.a=d
_.b=e
_.c=f
_.d=g},
bN:function bN(a,b,c,d,e,f,g,h,i,j,k){var _=this
_.cx=a
_.cy=b
_.db=c
_.dy=d
_.fx=e
_.id=f
_.k3=g
_.a=h
_.b=i
_.c=j
_.d=k},
bF:function bF(a,b,c,d,e,f,g,h,i){var _=this
_.cx=a
_.cy=b
_.db=c
_.dx=d
_.dy=e
_.a=f
_.b=g
_.c=h
_.d=i},
iX:function iX(a){this.b=a},
cA:function cA(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
jR:function jR(){},
fp:function fp(){},
cP:function cP(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
ra:function ra(){},
hl:function hl(a){this.a=a},
lq:function lq(){},
lr:function lr(a,b,c,d,e,f,g,h,i,j,k,l){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.f=e
_.z=$
_.ay=f
_.ch=g
_.CW=h
_.cx=i
_.db=j
_.fr=k
_.fx=l},
q3:function q3(){},
iv(a){var s,r,q=A.z(a)
A:{if(q!=null){s=isFinite(q)
r=q}else{r=null
s=!1}if(s){s=J.t4(r)
break A}s=null
break A}return s},
c5(a){var s,r
try{s=B.p.aL(a,null)
return s}catch(r){if(A.aq(r) instanceof A.dh)return A.r(a)
else throw r}},
xg(a){var s,r,q,p,o,n,m,l=a.h(0,"id")
l=A.r(l==null?"":l)
s=a.h(0,"type")
r=a.h(0,"paint")
q=t.f
r=q.b(r)?r:B.X
p=a.h(0,"layout")
q=q.b(p)?p:B.X
o=A.z(a.h(0,"minzoom"))
A:{if(typeof o=="number"){p=o>0
n=o}else{n=null
p=!1}if(p){p=n
break A}p=-24
break A}m=A.z(a.h(0,"maxzoom"))
return new A.k3(l,s,a,r,q,p,m==null?30:m)},
iz(a,b){var s,r,q=A.aN(t.N)
for(s=b.length,r=0;r<b.length;b.length===s||(0,A.i)(b),++r)A.c4(a.h(0,b[r]),q)
return q},
vF(a){var s,r
A:{s=t.j.b(a)
if(s){r=J.l(a)
r=r.gi(a)>=1&&"feature-state"===r.h(a,0)}else r=!1
if(r){s=!0
break A}if(s){s=J.iC(a,A.BQ())
break A}s=!1
break A}return s},
c4(a,b){var s,r,q
if(t.j.b(a)){s=J.l(a)
if(s.gi(a)===2)r=(J.j(s.h(a,0),"get")||J.j(s.h(a,0),"has"))&&typeof s.h(a,1)=="string"
else r=!1
if(r)b.A(0,A.af(s.h(a,1)))
if(s.gK(a))r=J.j(s.h(a,0),"feature-state")||J.j(s.h(a,0),"id")
else r=!1
if(r)b.A(0,"$id")
if(s.gK(a))r=J.j(s.h(a,0),"within")||J.j(s.h(a,0),"distance")
else r=!1
if(r)b.A(0,"$geometry:"+B.p.aL(a,null))
for(s=s.gn(a);s.k();)A.c4(s.gl(),b)}else if(t.f.b(a)){q=a.h(0,"property")
if(typeof q=="string")b.A(0,q)}},
Ax(a){var s,r,q,p,o,n,m,l,k=null,j=t.j
if(!j.b(a)||J.J(a)!==4)return k
s=new Float64Array(8)
for(r=J.l(a),q=0;q<4;++q){p=r.h(a,q)
if(!j.b(p)||J.J(p)<2)return k
o=J.l(p)
n=o.h(p,0)
if(!(typeof n=="number"))if(typeof n=="string"){m=A.a8(n)
n=m}else{if(A.V(n))m=n?1:0
else m=k
n=m}l=o.h(p,1)
if(!(typeof l=="number"))if(typeof l=="string"){o=A.a8(l)
l=o}else{if(A.V(l))o=l?1:0
else o=k
l=o}if(n==null||l==null)return k
o=q*2
if(!(o<8))return A.a(s,o)
s[o]=(n+180)/360;++o
m=A.qR(l)
if(!(o<8))return A.a(s,o)
s[o]=m}return s},
BG(a){var s,r,q,p,o,n,m,l=null,k=t.j
if(k.b(a)){s=J.l(a)
s=s.gi(a)===2&&J.j(s.h(a,0),"literal")}else s=!1
r=s?J.F(a,1):a
if(k.b(r)){k=J.l(r)
k=k.gC(r)||k.gi(r)>4}else k=!0
if(k)return l
k=A.b([],t.nn)
for(s=J.D(r);s.k();){q=s.gl()
if(typeof q=="number")p=q
else if(typeof q=="string")p=A.a8(q)
else if(A.V(q))p=q?1:0
else p=l
k.push(p==null?l:p)}if(B.c.t(k,l))return l
s=k.length
p=s>=1
o=p?k[0]:l
if(!p)throw A.h(A.aW("Pattern matching error"))
p=t.n
switch(s){case 1:o.toString
k=A.b([o,o,o,o],p)
break
case 2:o.toString
if(1>=s)return A.a(k,1)
k=k[1]
k.toString
p=A.b([o,k,o,k],p)
k=p
break
case 3:o.toString
if(1>=s)return A.a(k,1)
n=k[1]
n.toString
if(2>=s)return A.a(k,2)
k=k[2]
k.toString
p=A.b([o,n,k,n],p)
k=p
break
default:o.toString
if(1>=s)return A.a(k,1)
n=k[1]
n.toString
if(2>=s)return A.a(k,2)
m=k[2]
m.toString
if(3>=s)return A.a(k,3)
k=k[3]
k.toString
p=A.b([o,n,m,k],p)
k=p
break}return k},
R(a,b){var s,r,q=A.t(b)
if(a==null)return q
s=A.t(a)
if(typeof b=="string"&&A.aO(b)!=null){r=t.f.b(a)?a.h(0,"default"):null
return new A.q8(s,A.aO(r)!=null?r:null,q)}return new A.q9(s,q)},
AG(a){var s,r,q="viewport-y",p=new A.q6(a),o=a.h(0,"symbol-z-order")
if(o==null)o="auto"
s=J.az(o)
r=!s.G(o,q)&&a.h(0,"symbol-sort-key")!=null
if(!s.G(o,q))s=s.G(o,"auto")&&!r
else s=!0
if(s)p=p.$2("text-overlap","text-allow-overlap")||p.$2("icon-overlap","icon-allow-overlap")||J.j(a.h(0,"text-ignore-placement"),!0)||J.j(a.h(0,"icon-ignore-placement"),!0)
else p=!1
return p},
qt(a,b){var s,r=a.h(0,b+"-overlap")
A:{if(typeof r=="string"){s=r
break A}s=J.j(a.h(0,b+"-allow-overlap"),!0)?"always":"never"
break A}return s},
Ah(a,b){var s,r,q,p,o,n,m=t.j,l=null,k=!1,j=!1
if(m.b(a)){s=J.l(a)
if(s.gi(a)===2){k="literal"===s.h(a,0)
if(k){l=s.h(a,1)
j=m.b(l)}}}if(j){j=k?l:J.F(a,1)
t.W.a(j)
r=j}else r=a
if(m.b(r)&&J.J(r)>=2){q=A.b([],t.s)
p=A.b([],t.I)
for(j=J.l(r),o=0;s=o+1,s<j.gi(r);o+=2){n=j.h(r,o)
if(typeof n=="string"){q.push(n)
p.push(A.rU(j.h(r,s)))}}if(q.length!==0)return new A.f(q,p)}if(m.b(b)){m=J.t7(b,t.N)
m=A.T(m,m.$ti.j("k.E"))}else m=B.a7
return new A.f(m,null)},
vv(a){var s
if(a!=null)if(t.j.b(a)){s=J.l(a)
s=s.gi(a)===2&&s.a4(a,new A.qm())}else s=!1
else s=!0
return s},
rU(a){var s,r,q=t.j
if(q.b(a)){s=J.l(a)
s=s.gi(a)===2&&J.j(s.h(a,0),"literal")}else s=!1
r=s?J.F(a,1):a
if(!q.b(r)||J.J(r)!==2)return B.au
q=J.l(r)
s=A.z(q.h(r,0))
if(s==null)s=0
q=A.z(q.h(r,1))
return new A.f(s,q==null?0:q)},
vj(a,b){var s,r
if(t.j.b(a)){s=J.l(a)
s=s.gK(a)&&s.a4(a,new A.oH())}else s=!1
if(s){s=A.b([],t.V)
for(r=J.D(a);r.k();)s.push(A.t(r.gl()))
return s}return A.b([A.t(a==null?b:a)],t.V)},
vA(a,b){var s,r,q,p,o=t.j.b(a)?a:[a],n=t.n,m=A.b([],n)
for(s=J.D(o);s.k();){r=s.gl()
if(typeof r=="number")q=r
else if(typeof r=="string"){p=A.a8(r)
q=p}else{if(A.V(r))p=r?1:0
else p=null
q=p}if(q!=null)m.push(q)}return m.length===0?A.b([b],n):m},
AA(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=A.b([],t.lN),e=null,d=!1
if(t.f.b(a)){s=a.h(0,"stops")
if(s==null)r=a.H("stops")
else r=!0
if(r)if(t.j.b(s)){d=a.h(0,"property")==null
e=s}}if(d)for(d=J.D(e),r=t.j;d.k();){q=d.gl()
if(r.b(q)&&J.J(q)===2){p=J.l(q)
f.push(new A.f(p.h(q,0),p.h(q,1)))}}else{d=t.j
r=!1
if(d.b(a)){p=J.l(a)
if(p.gi(a)>=3)if("step"===p.h(a,0)){o=p.h(a,1)
if(d.b(o)){t.W.a(o)
d=J.l(o)
if(d.gi(o)===1)d="zoom"===d.h(o,0)
else d=r}else d=r}else d=r
else d=r}else d=r
if(d){d=J.l(a)
n=d.h(a,2)
m=d.a3(a,3)
f.push(new A.f(-1/0,n))
for(l=0;d=l+1,r=m.length,d<r;l+=2){if(!(l<r))return A.a(m,l)
f.push(new A.f(m[l],m[d]))}}else return B.a9}k=A.b([],t.bU)
for(d=f.length,j=0;j<f.length;f.length===d||(0,A.i)(f),++j){r=f[j]
i=r.a
if(typeof i=="number")p=i==1/0||i==-1/0
else p=!1
if(p)h=i
else{if(typeof i=="number")p=i
else if(typeof i=="string")p=A.a8(i)
else if(A.V(i))p=i?1:0
else p=null
h=p==null?null:p}g=A.q2(r.b)
if(h==null||g==null)return B.a9
k.push(new A.f(h,g))}return k},
Az(a){var s=A.b([],t.w)
new A.q0(s).$1(a)
return s},
zY(a,b){var s,r,q=a.length,p=b.length
if(q!==p)return!1
for(s=0;s<q;++s){r=a[s]
if(!(s<p))return A.a(b,s)
if(r!==b[s])return!1}return!0},
q2(a){var s,r,q,p,o,n,m,l=null,k=t.j
if(k.b(a)){s=J.l(a)
s=s.gi(a)===2&&J.j(s.h(a,0),"literal")}else s=!1
r=s?J.F(a,1):a
if(!k.b(r)||J.J(r)<2)return l
k=J.l(r)
s=k.gi(r)
q=new Float64Array(s)
for(p=0,o=0;o<s;++o){n=k.h(r,o)
if(!(typeof n=="number"))if(typeof n=="string"){m=A.a8(n)
n=m}else{if(A.V(n))m=n?1:0
else m=l
n=m}if(n==null||n<0)return l
q[o]=n
if((o&1)===1)p+=n}return p<=0?l:q},
AO(a){var s,r,q,p,o,n,m,l
A:{if(a==null){s=B.cF
break A}s=t.j
r=s.b(a)
q=null
p=!1
o=!1
if(r){n=J.l(a)
if(n.gi(a)===2){p="literal"===n.h(a,0)
if(p){q=n.h(a,1)
s=s.b(q)}else s=o}else s=o}else s=o
if(s){s=p?q:J.F(a,1)
t.W.a(s)
break A}if(r){s=!A.vt(a)
m=a}else{m=null
s=!1}if(s){s=m
break A}s=B.a8
break A}r=A.b([],t.s)
for(s=J.D(s);s.k();){l=s.gl()
if(typeof l=="string")r.push(l)}return r},
AP(a){if(B.d.t(a,"black")||B.d.t(a,"heavy"))return 900
if(B.d.t(a,"extrabold")||B.d.t(a,"extra bold"))return 800
if(B.d.t(a,"semibold")||B.d.t(a,"semi bold")||B.d.t(a,"demi"))return 600
if(B.d.t(a,"bold"))return 700
if(B.d.t(a,"medium"))return 500
if(B.d.t(a,"light"))return 300
if(B.d.t(a,"thin"))return 100
return 400},
k3:function k3(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
ma:function ma(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
q8:function q8(a,b,c){this.a=a
this.b=b
this.c=c},
q9:function q9(a,b){this.a=a
this.b=b},
q6:function q6(a){this.a=a},
qm:function qm(){},
oH:function oH(){},
q0:function q0(a){this.a=a},
q1:function q1(a){this.a=a},
eq(a){var s,r,q=a.h(0,"bounds"),p=A.z(a.h(0,"minzoom"))
p=p==null?null:B.b.D(p)
if(p==null)p=0
if(t.j.b(q)){s=J.l(q)
s=s.gi(q)===4&&s.a4(q,new A.lW())}else s=!1
if(s){s=A.b([],t.n)
for(r=J.D(q);r.k();)s.push(A.a1(r.gl()))}else s=null
return new A.lV(p,s,J.j(a.h(0,"scheme"),"tms"))},
lV:function lV(a,b,c){this.a=a
this.b=b
this.c=c},
lW:function lW(){},
lX:function lX(a){this.a=a},
lY:function lY(a){this.a=a},
cl:function cl(){},
bJ:function bJ(a,b,c,d,e,f){var _=this
_.f=a
_.r=b
_.w=c
_.x=d
_.b=e
_.c=f},
cj:function cj(a,b,c,d,e,f){var _=this
_.e=a
_.f=b
_.r=c
_.w=d
_.b=e
_.c=f},
y5(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=B.p.aL(a,null),b=a.h(0,"source")
b.toString
A.H(b)
s=a.h(0,"sourceLayer")
s.toString
A.af(s)
r=A.oI(a.h(0,"filter"))
q=a.h(0,"text")
A:{if(q==null){p=new A.lA()
break A}p=A.vk(q)
break A}o=a.h(0,"icon")
B:{if(o==null){n=null
break B}n=A.Ar(o)
break B}m=A.t(a.h(0,"placement"))
l=a.h(0,"spacing")
l.toString
A.a1(l)
k=J.j(a.h(0,"textUpright"),!0)
j=J.j(a.h(0,"iconUpright"),!0)
i=a.h(0,"minZoom")
i.toString
A.a1(i)
h=a.h(0,"maxZoom")
h.toString
A.a1(h)
g=a.h(0,"sortKey")
C:{if(g==null){f=null
break C}f=A.t(g)
break C}e=a.h(0,"iconRotate")
e=A.t(e==null?0:e)
d=a.h(0,"paintKeys")
d.toString
return new A.lz(c,b,s,r,p,n,m,l,k,j,i,h,f,e,J.bd(t.j.a(d),t.N))},
lz:function lz(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o},
lA:function lA(){},
cQ:function cQ(a,b,c,d,e,f,g,h,i,j,k,l,m,n){var _=this
_.a=a
_.b=b
_.c=0
_.d=c
_.x=d
_.z=e
_.Q=f
_.ax=g
_.ay=h
_.ch=i
_.db=j
_.fy=k
_.k3=l
_.k4=m
_.dv=n},
t8(a){var s,r,q,p,o,n=J.l(a),m=n.gi(a),l=new Uint8Array(m),k=A.b([],t.t),j=A.b([],t.lW)
for(s=0,r=0;r<=n.gi(a);++r){q=r===n.gi(a)
if(!q){m=A.ba(B.W,n.h(a,r))
if(!(m<23))return A.a(B.v,m)
m=B.v[m]!==B.C}else m=!1
if(m)continue
p=q?r:r+1
if(p>s||k.length===0){o=A.yp(a,s,p,null,l)
m=o.r
m===$&&A.e()
k.push(m)
B.c.v(j,o.le())}s=p}return new A.iT(l,k,j)},
A7(a){var s,r,q,p
for(s=a.gn(a),r=0;s.k();){q=A.ba(B.W,s.gl())
if(!(q<23))return A.a(B.v,q)
p=B.v[q]
if(B.o===p||B.k===p||B.l===p){++r
continue}if(B.u===p&&r>0){--r
continue}if(B.C===p&&r===0)return!1
if(B.h===p&&r===0)return!1
if((B.i===p||B.E===p)&&r===0)return!0}return!1},
ox(a){var s
A:{if(B.h===a){s=B.h
break A}if(B.i===a||B.E===a||B.m===a||B.L===a){s=B.i
break A}s=null
break A}return s},
yp(a,b,c,d,e){var s,r,q,p=t.S,o=A.b([],t._)
for(s=J.l(a),r=b;r<c;++r){q=A.ba(B.W,s.h(a,r))
if(!(q<23))return A.a(B.v,q)
o.push(B.v[q])}p=new A.n7(a,b,e,o,A.u(p,p),A.aN(p))
p.ho(a,b,c,d,e)
return p},
ur(a){var s
switch(a){case 9001:s=12296
break
case 9002:s=12297
break
default:s=a
break}return s},
Bb(a,b,c){var s,r,q,p,o=A.T(b,t.S)
for(s=J.l(a),r=s.gi(a)-1;r>=0;--r){q=A.ba(B.W,s.h(a,r))
if(!(q<23))return A.a(B.v,q)
p=B.v[q]
q=!1
if(p!==B.S)if(p!==B.R)if(p!==B.C)if(p!==B.u)if(!(p===B.o||p===B.k||p===B.l))q=!(p===B.A||p===B.x||p===B.r||p===B.y||p===B.t||p===B.z)
if(q)break
if(!(r<o.length))return A.a(o,r)
o[r]=c}for(r=0;r<s.gi(a);++r){q=A.ba(B.W,s.h(a,r))
if(!(q<23))return A.a(B.v,q)
q=B.v[q]
if(q===B.A||q===B.x||q===B.r||q===B.y||q===B.t||q===B.z){if(r===0)q=c
else{q=r-1
if(!(q>=0&&q<o.length))return A.a(o,q)
q=o[q]}if(!(r<o.length))return A.a(o,r)
o[r]=q}}return A.v6(o,0)},
v6(a,b){var s,r,q,p,o,n,m,l,k,j,i=A.b([],t.lW)
for(s=0,r=1;q=a.length,r<=q;++r){if(r<q){p=a[r]
if(!(s>=0&&s<q))return A.a(a,s)
p=p===a[s]}else p=!1
if(p)continue
if(!(s>=0&&s<q))return A.a(a,s)
i.push(new A.fq(b+s,b+r,a[s]))
s=r}q=i.length
if(q===0)return i
for(o=0,n=127,m=0;m<q;++m){p=i[m].c
o=Math.max(o,p)
if((p&1)===1)n=Math.min(n,p)}for(l=o;l>=n;--l)for(r=0;q=i.length,r<q;++r){if(!(r>=0))return A.a(i,r)
if(i[r].c<l)continue
k=r
for(;;){if(!(k<q&&i[k].c>=l))break;++k}q=B.c.I(i,r,k)
p=A.a2(q).j("as<1>")
j=A.T(new A.as(q,p),p.j("a0.E"))
B.c.a_(i,r,k,j)
r=k}return i},
fq:function fq(a,b,c){this.a=a
this.b=b
this.c=c},
iT:function iT(a,b,c){this.a=a
this.b=b
this.c=c},
dw:function dw(a,b,c){this.a=a
this.b=b
this.c=c},
n7:function n7(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.d=c
_.e=d
_.r=_.f=$
_.w=e
_.x=f},
n8:function n8(){},
zP(a){var s,r=a.a,q=a.ax
if(q>=200)return q
if((r&4294967040)>>>0===3584)if(q===0){if(r!==3633)s=r>=3636&&r<=3639||r===3655
else s=!0
if(s)return 232
if(r>=3660&&r<=3662)return 232
if(r!==3761)s=r>=3764&&r<=3767||r===3771
else s=!0
if(s)return 230
if(r===3788||r===3789)return 230
if(r===3772)return 220}else if(r===3642)return 222
s=B.cR.h(0,q)
return s==null?q:s},
uj(a,b){var s=a.a.r
s===$&&A.e()
s=s.k9(b,a.b).a
return new A.cS(s[0],s[1],s[2],s[3])},
Bt(a,b,c){var s,r,q
for(s=0,r=1;q=b.length,r<=q;++r){if(r<q&&b[r].as)continue
A.z3(a,b,s,r,c)
s=r}},
z3(a,b,c,d,e){var s,r,q,p
if(d-c<2)return
for(s=c;s<d;++s){r=b.length
if(!(s>=0&&s<r))return A.a(b,s)
if(b[s].as)continue
q=s+1
for(;;){if(q<d){if(!(q<r))return A.a(b,q)
p=b[q].as}else p=!1
if(!p)break;++q}A.yP(a,b,s,q,e)
s=q-1}},
yP(a2,a3,a4,a5,a6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1
if(!(a4>=0&&a4<a3.length))return A.a(a3,a4)
s=a3[a4]
r=A.uj(a2,s.b)
r.b=r.b+s.cy
r.a=0
q=r.c=a2.b9(s.b)
p=s.x
o=s.gdq()
n=!a6
if(n){m=0-s.ch
l=0-s.CW}else{m=0
l=0}k=r.a
j=r.b
i=r.d
h=new A.cS(k,j,q,i)
g=new A.cS(k,j,q,i)
for(f=a4+1,q=o>1,k=p!==0,e=o-1,d=-1,c=255;f<a5;++f){if(!(f<a3.length))return A.a(a3,f)
b=a3[f]
a=A.zP(b)
if(a===0){j=b.ch
i=b.CW
if(n){m-=j
l-=i}else{m+=j
l+=i}continue}if(q){a0=(b.z>0?0:b.y)-1
if(!k||p!==b.x||a0>=o)a0=e
if(d!==a0){j=r.a
i=r.b
a1=r.c
h=new A.cS(j,i,a1,r.d)
h.a=j+(a6?e-a0:a0)*a1/o
h.c=a1/o
d=a0
c=255}}if(c!==a){g=new A.cS(h.a,h.b,h.c,h.d)
c=a}A.zQ(a2,b,g,a,a6)
b.CW=b.ch=0
b.cx+=m
b.cy+=l}},
zQ(a,b,c,d,e){var s,r,q,p,o=A.uj(a,b.b),n=a.a.c
n===$&&A.e()
s=n/16|0
b.cy=b.cx=0
A:{n=233!==d
if(!n||234===d){r=c.a
q=o.c
p=o.a
q/=2
r=b.cx=e?r-q-p:r+c.c-q-p
break A}if(200===d||218===d||228===d){r=b.cx=c.a-o.a
break A}if(216===d||222===d||232===d){r=b.cx=c.a+c.c-o.c-o.a
break A}r=b.cx=c.a+(c.c-o.c)/2-o.a}b.cx=r<0?Math.ceil(r):Math.floor(r)
B:{if(!n||218===d||220===d||222===d){c.d-=s
A.v4(b,c,o,s)
break B}if(200===d||202===d){A.v4(b,c,o,s)
break B}if(234===d||228===d||230===d||232===d){c.b+=s
c.d-=s
A.v3(b,c,o,s)
break B}if(214===d||216===d)A.v3(b,c,o,s)}},
v4(a,b,c,d){var s=b.b,r=b.d
s=a.cy=s+r-c.b
if(d>0===s>0){s=b.d=r-s
a.cy=0}else s=r
b.d=s+c.d},
v3(a,b,c,d){var s,r=b.b,q=a.cy=r-(c.b+c.d)
if(d>0!==q>0){r=-q/2
s=r<0?Math.ceil(r):Math.floor(r)
r=b.b+=s
b.d-=s
a.cy+=s}q=c.d
b.b=r-q
b.d+=q},
cS:function cS(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
bR:function bR(a,b){var _=this
_.a=a
_.b=b
_.e=_.d=_.c=0
_.w=_.r=_.f=!1
_.z=_.y=_.x=0
_.at=_.as=_.Q=!1
_.ax=0
_.ay=!1
_.dx=_.db=_.cy=_.cx=_.CW=_.ch=0},
eT:function eT(a,b){this.a=a
this.b=b},
k9:function k9(){},
kn:function kn(a,b){this.a=a
this.b=b},
kf:function kf(a,b){this.a=a
this.b=b},
ke:function ke(a,b){this.a=a
this.b=b},
km:function km(a){this.a=a},
kj:function kj(a,b){this.a=a
this.b=b},
kk:function kk(a,b){this.a=a
this.b=b},
kl:function kl(a,b){this.a=a
this.b=b},
kg:function kg(a,b){this.a=a
this.b=b},
kh:function kh(a,b){this.a=a
this.b=b},
ki:function ki(a,b){this.a=a
this.b=b},
kd:function kd(a,b){this.a=a
this.b=b},
ka:function ka(a,b){this.a=a
this.b=b},
kb:function kb(a,b){this.a=a
this.b=b},
kc:function kc(a,b){this.a=a
this.b=b},
wX(a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6=null,a7=A.c8(a8,0,a6)
try{s=0
if(A.qX(a7,0)==="ttcf")s=a7.getUint32(12,!1)
r=a7.getUint32(s,!1)
if(!J.j(r,65536)&&A.qX(a7,s)!=="true")throw A.h(B.bG)
q=A.u(t.N,t.S)
p=0
n=t.t
for(;;){m=p
l=s
if(typeof l!=="number")return l.af()
l=a7.getUint16(l+4,!1)
if(typeof m!=="number")return m.cB()
if(!(m<l))break
m=s
if(typeof m!=="number")return m.af()
l=p
if(typeof l!=="number")return l.ap()
o=m+12+l*16
l=a7
m=o
m=A.aQ(A.b([l.getUint8(m),l.getUint8(m+1),l.getUint8(m+2),l.getUint8(m+3)],n),0,a6)
l=o
if(typeof l!=="number")return l.af()
J.fh(q,m,a7.getUint32(l+8,!1))
m=p
if(typeof m!=="number")return m.af()
p=m+1}n=a7
m=q
l=new A.ji(n,m)
k=l.aR("head")
j=l.aR("maxp")
i=l.aR("hhea")
h=n.getUint16(k+18,!1)
l.c!==$&&A.an()
l.c=h
h=n.getUint16(j+4,!1)
l.d!==$&&A.an()
l.d=h
g=n.getInt16(i+4,!1)
l.e!==$&&A.an()
l.e=g
g=n.getInt16(i+6,!1)
l.f!==$&&A.an()
l.f=g
g=l.aR("loca")
f=l.aR("glyf")
e=n.getInt16(k+50,!1)
d=l.aR("hmtx")
c=Math.max(1,n.getUint16(i+34,!1))
b=m.h(0,"gvar")
l.r!==$&&A.an()
l.r=new A.jK(n,e===1,h,g,f,d,c,b)
b=A.wr(n,m.h(0,"fvar"),m.h(0,"avar"))
l.w!==$&&A.an()
l.w=b
b=new A.mB(n)
b.hk(n,l.aR("cmap"))
l.x!==$&&A.an()
l.x=b
a=m.h(0,"GDEF")
if(a==null)h=a6
else{h=A.qY(n,a,4)
g=A.qY(n,a,10)
f=a+2
e=n.getUint16(f,!1)>=2?A.qY(n,a,12):a6
h=new A.jp(n,h,g,e,n.getUint16(f,!1)>=3&&n.getUint32(a+14,!1)!==0?new A.fY(n,a+n.getUint32(a+14,!1)):a6)}l.y!==$&&A.an()
l.y=h
a0=m.h(0,"GSUB")
a1=m.h(0,"GPOS")
h=a0==null?a6:A.tN(n,a0,7)
l.z!==$&&A.an()
l.z=h
h=a1==null?a6:A.tN(n,a1,9)
l.Q!==$&&A.an()
l.Q=h
a2=m.h(0,"kern")
h=a2==null?a6:A.xh(n,a2)
l.as!==$&&A.an()
l.as=h
a3=m.h(0,"HVAR")
if(a3!=null){l.at=new A.fY(n,a3+n.getUint32(a3+4,!1))
a4=n.getUint32(a3+8,!1)
l.ax=a4===0?a6:new A.j1(n,a3+a4)}return l}catch(a5){if(t.b0.b(A.aq(a5)))throw A.h(B.bs)
else throw a5}},
wW(a,b){var s,r=a.d
r===$&&A.e()
s=new Int32Array(r)
B.B.a7(s,0,r,-1)
return new A.dd(a,b,s)},
ji:function ji(a,b){var _=this
_.a=a
_.b=b
_.as=_.Q=_.z=_.y=_.x=_.w=_.r=_.f=_.e=_.d=_.c=$
_.ax=_.at=null},
dd:function dd(a,b,c){this.a=a
this.b=b
this.c=c},
jj:function jj(){},
mB:function mB(a){var _=this
_.a=a
_.c=_.b=null
_.d=!1},
ty(a,b,c,d,e){var s,r,q
if(c<b){s=a.a
if(!(c<s.length))return A.a(s,c)
s[c]=s[c]+d
s=a.b
if(!(c<s.length))return A.a(s,c)
s[c]=s[c]+e}else{s=a.e
r=(c-b)*2
if(!(r>=0&&r<8))return A.a(s,r)
q=s[r]
s.$flags&2&&A.q(s)
s[r]=q+d;++r
if(!(r<8))return A.a(s,r)
s[r]=s[r]+e}},
x4(a3,a4,a5,a6,a7,a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2
for(s=a5.length,r=a8.length,q=t.t,p=a6.length,o=a6.$flags|0,n=a7.length,m=a7.$flags|0,l=0,k=0;k<a5.length;a5.length===s||(0,A.i)(a5),++k){j=a5[k]
i=A.b([],q)
for(h=l;h<=j;++h){if(!(h>=0&&h<r))return A.a(a8,h)
if(a8[h])i.push(h)}g=i.length
if(g!==0&&g<=j-l)for(f=a3.length,e=a4.length,d=0;d<g;){c=i[d];++d
b=i[d%g]
for(h=c+1;;++h){if(h>j)h=l
if(h===b)break
if(!(h>=0&&h<f))return A.a(a3,h)
a=a3[h]
if(!(c>=0&&c<f))return A.a(a3,c)
a0=a3[c]
if(!(b>=0&&b<f))return A.a(a3,b)
a1=a3[b]
if(!(c<p))return A.a(a6,c)
a2=a6[c]
if(!(b<p))return A.a(a6,b)
a2=A.tz(a,a0,a1,a2,a6[b])
o&2&&A.q(a6)
if(!(h<p))return A.a(a6,h)
a6[h]=a2
if(!(h<e))return A.a(a4,h)
a2=a4[h]
if(!(c<e))return A.a(a4,c)
a1=a4[c]
if(!(b<e))return A.a(a4,b)
a0=a4[b]
if(!(c<n))return A.a(a7,c)
a=a7[c]
if(!(b<n))return A.a(a7,b)
a=A.tz(a2,a1,a0,a,a7[b])
m&2&&A.q(a7)
if(!(h<n))return A.a(a7,h)
a7[h]=a}}l=j+1}},
tz(a,b,c,d,e){var s,r,q,p,o
if(b===c)return d===e?d:0
s=(b<c?new A.aL([b,c,d,e]):new A.aL([c,b,e,d])).a
r=s[0]
q=s[1]
p=s[2]
o=s[3]
if(a<=r)return p
if(a>=q)return o
return p+(a-r)*(o-p)/(q-r)},
fR:function fR(a,b,c){this.a=a
this.b=b
this.c=c},
jC:function jC(a,b,c){this.a=a
this.b=b
this.c=c},
jD:function jD(a,b,c){this.a=a
this.b=b
this.c=c},
jB:function jB(a,b,c){this.a=a
this.b=b
this.c=c},
dx:function dx(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
jK:function jK(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
jN:function jN(a,b){this.a=a
this.b=b},
jL:function jL(a,b){this.a=a
this.b=b},
jM:function jM(a,b){this.a=a
this.b=b},
r8(a){var s,r
for(s=a&255,r=0;s!==0;s=s>>>1)r+=s&1
return r*2},
xK(a,b){var s
for(s=0;s<a.length;++s)A.tY(a,s,b,0)},
tY(a,b,c,d){var s,r,q,p,o,n,m=a.length
if(!(b>=0&&b<m))return A.a(a,b)
s=a[b]
r=s.db
if(r===0)return
s.db=0
q=b+r
if(q<0||q>=m||d>64)return
A.tY(a,q,c,d+1)
m=a.length
if(!(q>=0&&q<m))return A.a(a,q)
p=a[q]
if((s.dx&2)!==0){s.cy=s.cy+p.cy
return}o=s.cx=s.cx+p.cx
s.cy=s.cy+p.cy
if(c)for(n=q+1;n<=b;++n){if(!(n<m))return A.a(a,n)
o+=a[n].ch
s.cx=o}else for(n=q;n<b;++n){if(!(n<m))return A.a(a,n)
o-=a[n].ch
s.cx=o}},
kY:function kY(a,b,c,d){var _=this
_.y=a
_.a=b
_.b=c
_.c=d
_.d=$
_.e=0
_.r=_.f=!0
_.x=_.w=0},
l_:function l_(a,b){this.a=a
this.b=b},
kZ:function kZ(a,b,c){this.a=a
this.b=b
this.c=c},
ls:function ls(a,b,c){var _=this
_.y=1
_.a=a
_.b=b
_.c=c
_.d=$
_.e=0
_.r=_.f=!0
_.x=_.w=0},
lu:function lu(a,b){this.a=a
this.b=b},
lt:function lt(){},
lx:function lx(a,b){this.a=a
this.b=b},
lv:function lv(a,b,c){this.a=a
this.b=b
this.c=c},
lw:function lw(a,b,c){this.a=a
this.b=b
this.c=c},
xh(a,b){var s,r,q,p,o,n,m,l,k,j,i=a.getUint16(b,!1)===1,h=i?a.getUint32(b+4,!1):a.getUint16(b+2,!1),g=b+(i?8:4),f=A.b([],t.gd)
for(s=!1,r=0;r<h;++r){q=g+4
if(i){p=a.getUint32(g,!1)
o=a.getUint16(q,!1)
n=o&255
m=(o&32768)===0
l=(o&16384)!==0
k=(o&8192)!==0
j=g+8}else{p=a.getUint16(g+2,!1)
o=a.getUint16(q,!1)
n=o>>>8
m=(o&1)!==0
k=(o&2)!==0
l=(o&4)!==0
j=g+6}if(n===0&&m&&!k){f.push(new A.f(j,l))
s=B.a5.dP(s,l)}if(p===0)break
g+=p}return f.length===0?null:new A.k6(a,f,s)},
k6:function k6(a,b,c){this.a=a
this.b=b
this.c=c},
aI(a,b,c){var s,r,q,p,o,n=a.getUint16(b,!1),m=a.getUint16(b+2,!1)-1
if(n===1)for(s=b+4,r=0;r<=m;){q=B.a.L(r+m,1)
p=a.getUint16(s+q*2,!1)
if(c<p)m=q-1
else if(c>p)r=q+1
else return q}else if(n===2)for(s=b+4,r=0;r<=m;){q=B.a.L(r+m,1)
o=s+q*6
if(c<a.getUint16(o,!1))m=q-1
else if(c>a.getUint16(o+2,!1))r=q+1
else return a.getUint16(o+4,!1)+c-a.getUint16(o,!1)}return-1},
c3(a,b,c){var s,r,q,p,o,n,m=a.getUint16(b,!1)
if(m===1){s=c-a.getUint16(b+2,!1)
return s>=0&&s<a.getUint16(b+4,!1)?a.getUint16(b+6+s*2,!1):0}if(m===2){r=a.getUint16(b+2,!1)-1
for(q=b+4,p=0;p<=r;){o=B.a.L(p+r,1)
n=q+o*6
if(c<a.getUint16(n,!1))r=o-1
else if(c>a.getUint16(n+2,!1))p=o+1
else return a.getUint16(n+4,!1)}}return 0},
qY(a,b,c){var s=a.getUint16(b+c,!1)
return s===0?null:b+s},
tN(a,b,c){var s=a.getUint16(b+4,!1),r=a.getUint16(b+6,!1),q=a.getUint16(b+8,!1),p=a.getUint16(b+2,!1)>=1&&a.getUint32(b+10,!1)!==0?b+a.getUint32(b+10,!1):null
return new A.k4(a,c,b+s,b+r,b+q,p,A.u(t.S,t.e1))},
jp:function jp(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
dj:function dj(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
k4:function k4(a,b,c,d,e,f,g){var _=this
_.a=a
_.c=b
_.d=c
_.e=d
_.f=e
_.r=f
_.w=g},
k5:function k5(a,b){this.a=a
this.b=b},
wr(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e
if(b==null)return null
s=b+a.getUint16(b+4,!1)
r=a.getUint16(b+8,!1)
q=a.getUint16(b+10,!1)
p=A.b([],t.d1)
for(o=t.t,n=0;n<r;++n){m=s+n*q
p.push(new A.fP(A.aQ(A.b([a.getUint8(m),a.getUint8(m+1),a.getUint8(m+2),a.getUint8(m+3)],o),0,null),a.getInt32(m+4,!1)/65536,a.getInt32(m+8,!1)/65536,a.getInt32(m+12,!1)/65536))}l=A.b([],t.eH)
if(c!=null&&a.getUint16(c,!1)===1){k=c+8
o=t.I
m=c+6
n=0
for(;;){if(!(n<a.getUint16(m,!1)&&n<r))break
j=a.getUint16(k,!1)
i=A.b([],o)
for(h=k+2,g=k+4,f=0;f<j;++f){e=f*4
i.push(new A.f(a.getInt16(h+e,!1)/16384,a.getInt16(g+e,!1)/16384))}l.push(i)
k+=2+j*4;++n}}return new A.iS(p,l)},
wq(a,b){var s,r,q,p,o,n,m,l
if(a.length<2)return b
if(b<=B.c.gq(a).a)return B.c.gq(a).b
for(s=a.length,r=1;r<s;++r){q=a[r]
p=q.a
o=q.b
if(b>p)continue
n=a[r-1]
m=n.a
l=n.b
return p===m?o:l+(b-m)*(o-l)/(p-m)}return B.c.gF(a).b},
vG(a,b,c,d){var s,r,q,p,o,n,m,l
for(s=a.length,r=1,q=0;q<s;++q){p=b.$1(q)
if(p===0)continue
o=a[q]
if(o===p)continue
if(c!=null&&d!=null){n=c.$1(q)
m=d.$1(q)
l=!0
if(!(n>p))if(!(p>m))if(n<0)l=m>0
else l=!1
if(l)continue
if(o<=n||o>=m)return 0
r*=o<p?(o-n)/(p-n):(m-o)/(m-p)}else{if(o===0||o<Math.min(0,p)||o>Math.max(0,p))return 0
r*=o/p}}return r},
fP:function fP(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
iS:function iS(a,b){this.a=a
this.b=b},
fY:function fY(a,b){var _=this
_.a=a
_.b=b
_.d=_.c=$},
jU:function jU(a,b){this.a=a
this.b=b},
jV:function jV(a,b){this.a=a
this.b=b},
jW:function jW(a,b){this.a=a
this.b=b},
j1:function j1(a,b){this.a=a
this.b=b},
rH(a){var s,r=!0
if(!(a>=1536&&a<=2303))if(!(a>=64336&&a<=65023))r=a>=65136&&a<=65279
if(!r)return 0
s=A.vx(a)
return s===6||s===7?3:s},
vw(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=new A.qn(a),d=A.b([],t.t)
for(s=!1,r=0;q=a.length,r<q;++r){if(!(r>=0))return A.a(a,r)
p=a[r]
o=A.rH(p)
n=!1
if(o===1){d.push(p)
continue}m=e.$1(r)
if(p===1604&&m!=null){if(m>>>0!==m||m>=a.length)return A.a(a,m)
l=A.f9(B.aO,5,a[m])
k=l<0?null:B.c.I(B.aO,l+1,l+5)}else k=null
if(k!=null){q=s?1:0
if(!(q<k.length))return A.a(k,q)
j=k[q]
q=j===0
d.push(q?p:j)
i=r+1
m.toString
for(;i<m;++i){if(!(i<a.length))return A.a(a,i)
d.push(a[i])}if(q){if(!(m>=0&&m<a.length))return A.a(a,m)
q=a[m]}else q=-1
d.push(q)
r=m
s=n
continue}if(s)h=o===2||o===3||o===5
else h=!1
if(o===2||o===4||o===5)if(m!=null){if(m>>>0!==m||m>=a.length)return A.a(a,m)
q=A.rH(a[m])
q=q===2||q===3||q===5
g=q}else g=n
else g=n
l=A.f9(B.aX,5,p)
f=l<0?null:B.c.I(B.aX,l+1,l+5)
if(f==null)j=0
else{if(h)q=g?3:1
else q=g?2:0
if(!(q<f.length))return A.a(f,q)
j=f[q]}d.push(j===0?p:j)
s=g}return d},
qn:function qn(a){this.a=a},
vr(a,b,c){var s={},r=new A.ac(new Float64Array(256))
s.a=s.b=0
a.lf(new A.qa(s,b,c,r),new A.qb(s,b,c),new A.qc(s,b,c,r))
return r},
vm(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i=b*c,h=new Float32Array(i+2)
for(s=0;s<a.b;s+=4){r=a.a
q=r.length
if(!(s<q))return A.a(r,s)
p=r[s]
o=s+1
if(!(o<q))return A.a(r,o)
o=r[o]
n=s+2
if(!(n<q))return A.a(r,n)
n=r[n]
m=s+3
if(!(m<q))return A.a(r,m)
A.zE(h,b,c,p+d,o+e,n+d,r[m]+e)}l=new Float32Array(i)
for(k=0,s=0;s<i;++s){k+=h[s]
j=Math.abs(k)
if(j<0.001953125)r=0
else r=j>0.998046875?1:j
l[s]=r}return l},
zE(b0,b1,b2,b3,b4,b5,b6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9
if(b4===b6)return
if(b4<b6)s=1
else{r=b6
b6=b4
b4=r
r=b5
b5=b3
b3=r
s=-1}q=(b5-b3)/(b6-b4)
p=b4<0?b3-b4*q:b3
o=Math.min(b2,B.b.am(b6))
for(n=Math.max(0,B.b.J(b4)),m=b0.length,l=b0.$flags|0;n<o;n=j,p=h){k=n*b1
j=n+1
i=Math.min(j,b6)-Math.max(n,b4)
h=p+q*i
g=i*s
f=p<h
e=f?p:h
d=f?h:p
c=Math.floor(e)
b=B.b.D(c)
a=Math.ceil(d)
a0=B.b.D(a)
f=k+b
if(a0<=b+1){if(!(f>=0&&f<m))return A.a(b0,f)
a1=b0[f]
a2=g*(0.5*(p+h)-c)
l&2&&A.q(b0)
b0[f]=a1+(g-a2);++f
if(!(f<m))return A.a(b0,f)
b0[f]=b0[f]+a2}else{a3=1/(d-e)
a4=e-c
a1=0.5*a3
a2=1-a4
a5=a1*a2*a2
a6=d-a+1
a7=a1*a6*a6
if(!(f>=0&&f<m))return A.a(b0,f)
a1=b0[f]
l&2&&A.q(b0)
b0[f]=a1+g*a5
a8=b+2;++f
if(a0===a8){if(!(f<m))return A.a(b0,f)
b0[f]=b0[f]+g*(1-a5-a7)}else{a9=a3*(1.5-a4)
if(!(f<m))return A.a(b0,f)
b0[f]=b0[f]+g*(a9-a5)
for(f=a0-1,a1=g*a3;a8<f;++a8){a2=k+a8
if(!(a2>=0&&a2<m))return A.a(b0,a2)
b0[a2]=b0[a2]+a1}f=k+a0-1
if(!(f>=0&&f<m))return A.a(b0,f)
b0[f]=b0[f]+g*(1-(a9+(a0-b-3)*a3)-a7)}f=k+a0
if(!(f>=0&&f<m))return A.a(b0,f)
b0[f]=b0[f]+g*a7}}},
vh(a){var s,r,q,p,o,n,m,l,k
for(s=a.b,r=a.a,q=r.length,p=1/0,o=1/0,n=-1/0,m=-1/0,l=0;l<s;l+=2){if(!(l<q))return A.a(r,l)
k=r[l]
p=Math.min(p,k)
n=Math.max(n,k)
k=l+1
if(!(k<q))return A.a(r,k)
k=r[k]
o=Math.min(o,k)
m=Math.max(m,k)}return new A.aL([p,o,n,m])},
vI(a,b,c){var s,r,q,p,o,n,m,l,k=b*c,j=new Float64Array(k),i=new Float64Array(k)
for(s=a.length,r=0;r<k;++r){if(!(r<s))return A.a(a,r)
q=a[r]
if(q>=1)i[r]=1e20
else if(q<=0)j[r]=1e20
else{p=0.5-q
j[r]=p>0?p*p:0
i[r]=p<0?p*p:0}}o=Math.max(b,c)
n=new Float64Array(o)
m=new Float64Array(o+1)
l=new Int32Array(o)
A.uR(j,b,c,n,l,m)
A.uR(i,b,c,n,l,m)
for(r=0;r<k;++r)j[r]=Math.sqrt(j[r])-Math.sqrt(i[r])
return j},
B0(a,b,c,d,e){var s,r,q,p,o,n=A.vI(a,b,c),m=b*c,l=new Uint8Array(m),k=Math.max(0.5,e*1.5)
for(s=d+k,r=n.length,q=2*k,p=0;p<m;++p){if(!(p<r))return A.a(n,p)
o=(s-n[p])/q
if(o<0)o=0
else if(o>1)o=1
l[p]=B.b.D(o*o*(3-2*o)*255+0.5)}return l},
AN(b2,b3,b4,b5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0=24/b4*4,b1=A.vr(b3,b0,b5?0.2*b0:0)
if(b1.b===0)return null
s=A.vh(b1).a
r=s[0]
q=s[1]
p=s[2]
o=s[3]
n=B.b.J(r/4)
m=B.b.J(q/4)
l=Math.max(1,B.b.am(p/4)-n)
k=Math.max(1,B.b.am(o/4)-m)
j=l+6
i=k+6
h=j*4
g=i*4
f=A.vI(A.vm(b1,h,g,(3-n)*4,(3-m)*4),h,g)
s=j*i
e=new Uint8Array(s)
for(d=f.length,c=0;c<i;++c)for(b=c*j,a=c*4+2,a0=a-1,a1=0;a1<j;++a1){for(a2=a1*4+2,a3=a2-1,a4=a0,a5=0;a4<=a;++a4)for(a6=a4*h,a7=a3;a7<=a2;++a7){a8=a6+a7
if(!(a8>=0&&a8<d))return A.a(f,a8)
a5+=f[a8]}a9=255-255*(a5/4/4/8+0.25)
a2=b+a1
if(a9<0)a6=0
else a6=a9>255?255:B.b.M(a9)
if(!(a2>=0&&a2<s))return A.a(e,a2)
e[a2]=a6}return new A.aV(b2,e,l,k,n,-m,0)},
uR(a,b,c,d,e,f){var s,r
for(s=0;s<b;++s)A.uS(a,s,b,c,d,e,f)
for(r=0;r<c;++r)A.uS(a,r*b,1,b,d,e,f)},
uS(a,b,c,d,e,f,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g
for(s=a.length,r=e.$flags|0,q=0;q<d;++q){p=b+q*c
if(!(p>=0&&p<s))return A.a(a,p)
p=a[p]
r&2&&A.q(e)
if(!(q<e.length))return A.a(e,q)
e[q]=p}f.$flags&2&&A.q(f)
r=f.length
if(0>=r)return A.a(f,0)
f[0]=0
a0.$flags&2&&A.q(a0)
p=a0.length
if(0>=p)return A.a(a0,0)
a0[0]=-1e20
if(1>=p)return A.a(a0,1)
a0[1]=1e20
for(o=e.length,n=0,q=1;q<d;++q){m=q*q
do{if(!(n>=0&&n<r))return A.a(f,n)
l=f[n]
if(!(q<o))return A.a(e,q)
k=e[q]
if(!(l>=0&&l<o))return A.a(e,l)
j=(k-e[l]+m-l*l)/(q-l)/2
if(!(n<p))return A.a(a0,n)
if(j<=a0[n]){--n
k=n>-1}else k=!1}while(k);++n
if(!(n<r))return A.a(f,n)
f[n]=q
if(!(n<p))return A.a(a0,n)
a0[n]=j
m=n+1
if(!(m<p))return A.a(a0,m)
a0[m]=1e20}for(m=a.$flags|0,n=0,q=0;q<d;++q){for(;;){i=n+1
if(!(i>=0&&i<p))return A.a(a0,i)
if(!(a0[i]<q))break
n=i}if(!(n>=0&&n<r))return A.a(f,n)
l=f[n]
k=b+q*c
if(!(l>=0&&l<o))return A.a(e,l)
h=e[l]
g=q-l
m&2&&A.q(a)
if(!(k>=0&&k<s))return A.a(a,k)
a[k]=h+g*g}},
qb:function qb(a,b,c){this.a=a
this.b=b
this.c=c},
qa:function qa(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
qc:function qc(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
tu(a,b){var s,r,q,p,o,n,m,l=t.S,k=A.b([],t.cY)
for(s=J.S(a),r=s.gn(a);r.k();){q=A.wX(r.gl())
p=new Float64Array(0)
o=q.d
o===$&&A.e()
n=new Int32Array(o)
B.B.a7(n,0,o,-1)
k.push(new A.dd(q,p,n))}r=A.b([],t.s)
for(q=b!=null,m=0;m<s.gi(a);++m)r.push(A.tv(q&&m<J.J(b.a)?b.$ti.y[1].a(J.F(b.a,m)):""))
return new A.jz(k,r,A.u(t.N,t.J),A.u(l,t.oX),A.u(l,t.gp))},
tv(a){var s,r,q,p,o=A.b([],t.s)
for(s=B.d.dS(a.toLowerCase(),A.cg("[\\s_-]+",!1)),r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
if(p.length!==0&&!B.eT.t(0,p))o.push(p)}return B.c.cp(o)},
tw(a){return B.a.E(B.b.M(a/100)*100,100,900)},
rE(b9,c0,c1,c2,c3,c4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6=t.n,b7=A.b([],b6),b8=J.l(c0)
if(b8.gC(c0))return new A.f(b7,0)
s=c4==null?A.t8(c0).c:A.Bb(c0,c4.c,c4.b)
for(r=s.length,q=c2!==0,p=b9.c,o=J.S(c3),n=b9.r,m=c1/100,l=t.lG,k=t.of,j=0,i=0;i<s.length;s.length===r||(0,A.i)(s),++i){h=s[i]
g=b8.I(c0,h.a,h.b)
f=(h.c&1)===1
e=A.BD(g)
d=J.D(f?new A.as(e,A.a2(e).j("as<1>")):e)
c=!f
b=J.S(g)
while(d.k()){a=d.gl()
a0=b.I(g,a.a,a.b)
a2=o.gn(c3)
a=a.c
a3=0
for(;;){if(!a2.k()){a1=null
break}a3=a2.gl()
a4=a3*1000+B.a.E(B.b.M(m)*100,100,900)
a5=n.h(0,a4)
if(a5==null){a5=new A.hj(b9.fI(a3,c1),A.u(l,k))
n.m(0,a4,a5)
a4=a5}else a4=a5
a6=a4.hb(a0,f,a)
if(!B.B.t(a6.a,0)){a1=a6
break}}if(a1==null)return null
if(!(a3>=0&&a3<p.length))return A.a(p,a3)
a=p[a3].a.c
a===$&&A.e()
for(a2=a1.a,a4=a2.length,a5=a1.b,a7=a5.length,a8=a1.c,a9=a8.length,b0=a1.d,b1=b0.length,b2=0;b2<a4;++b2){if(!(b2<a7))return A.a(a5,b2)
b3=a5[b2]/a
b4=a2[b2]
if(!(b2<a9))return A.a(a8,b2)
b5=a8[b2]
if(!(b2<b1))return A.a(b0,b2)
B.c.v(b7,A.b([a3,b4,j+b5/a,-b0[b2]/a,b3],b6))
j+=b3
if(c&&q&&b3>0)j+=c2}}}return new A.f(b7,j)},
yY(a1,a2,a3,a4,a5,a6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=null,d=a2.a,c=A.b([],t.fC),b=t.t,a=A.b([],b),a0=A.b([],b)
for(s=0;s<d.length;++s){r=d[s]
if(r===32||r===160||r===12288){if(a0.length!==0)c.push(a0)
a0=A.b([],b)}else{if(a0.length===0)a.push(s)
if(!(s<d.length))return A.a(d,s)
a0.push(d[s])}}if(a0.length!==0)c.push(a0)
if(c.length<2)return A.b([a2],t.o)
q=new A.nT(a2,a,c)
b=A.rE(a1,B.bX,a3,a4,a6,e)
p=b==null?e:b.b
if(p==null)p=0.25
b=A.b([],t.n)
for(r=c.length,o=0;o<c.length;c.length===r||(0,A.i)(c),++o){n=c[o]
m=A.rE(a1,n,a3,a4,a6,e)
m=m==null?e:m.b
b.push(m==null?n.length*0.5:m)}l=B.c.cn(b,0,new A.nS())+p*(c.length-1)
if(l<=a5)return A.b([a2],t.o)
k=B.b.am(l/a5)
j=l/k
i=A.b([],t.o)
for(r=k-1,h=0,g=0,s=0;m=c.length,s<m;++s){m=s===h?0:p
if(!(s<b.length))return A.a(b,s)
f=b[s]
if(s>h){m=g+(m+f)
m=m>j&&m-j>j-g&&i.length<r}else m=!1
if(m){i.push(q.$2(h,s))
h=s
g=0}m=s===h?0:p
if(!(s<b.length))return A.a(b,s)
g+=m+b[s]}i.push(q.$2(h,m))
return i},
vy(a,b,c,d,e,f,g,h,i){var s,r,q,p,o={},n=a.kF(h),m=A.b([],t.o)
o.a=A.b([],t.t)
s=new A.qp(o,m,g,f,a,i,d,n)
for(r=new A.cM(b);r.k();){q=r.d
if(q===10||q===13||q===8232||q===8233){if(g)o.a.push(32)
else s.$0()
continue}p=o.a
p.push(q===9?32:q)}s.$0()
return A.zC(a,m,i,d,e,c,n,null)},
zC(a1,a2,a3,a4,a5,a6,a7,a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=A.b([],t.cb)
for(s=a2.length,r=0;r<a2.length;a2.length===s||(0,A.i)(a2),++r){q=a2[r]
p=A.rE(a1,q.a,a3,a4,a7,q)
if(p==null)return null
a0.push(p)}o=B.c.cn(a0,0,new A.og())
s=J.iD(a7)
n=a1.c
if(s>>>0!==s||s>=n.length)return A.a(n,s)
s=n[s].a
n=s.c
n===$&&A.e()
m=s.e
m===$&&A.e()
s=s.f
s===$&&A.e()
l=a8==null?(m/n- -s/n)/2:a8
s=t.n
k=A.b([],s)
for(n=A.jT(a0,0,t.hT),m=J.D(n.a),n=n.b,j=new A.ca(m,n),i=a6>0,h=a6<0;j.k();){g=j.c
g=g>=0?new A.f(n+g,m.gl()):A.Z(A.ai())
f=g.b
e=f.a
d=f.b
A:{if(h){c=0
break A}if(i){c=o-d
break A}c=(o-d)/2
break A}b=(g.a+0.5)*a5+l
for(g=J.l(e),a=0;a<g.gi(e);a+=5)B.c.v(k,A.b([g.h(e,a),g.h(e,a+1),g.h(e,a+2)+c,g.h(e,a+3)+b,g.h(e,a+4)],s))}s=new Float32Array(A.N(k))
n=a0.length
return new A.lc(s,o,n*a5,n)},
jz:function jz(a,b,c,d,e){var _=this
_.c=a
_.d=b
_.e=c
_.f=d
_.r=e},
jA:function jA(a,b){this.a=a
this.b=b},
lc:function lc(a,b,c,d){var _=this
_.d=a
_.e=b
_.f=c
_.r=d},
nT:function nT(a,b,c){this.a=a
this.b=b
this.c=c},
nS:function nS(){},
qp:function qp(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
og:function og(){},
tU(a){return new A.aV(a,new Uint8Array(0),0,0,0,0,0)},
x3(a){var s,r,q,p,o,n=A.b([],t.x),m=a.length,l=new A.eN(a,0,m)
while(l.b<m){s=l.B()
r=s&7
if(s>>>3===1&&r===2){q=l.fO()
for(p=q.c;q.b<p;){s=q.B()
o=s&7
if(s>>>3===3&&o===2)n.push(A.x2(q.fO()))
else q.V(0,o)}}else l.V(0,r)}return n},
x2(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=new Uint8Array(0)
for(s=a.c,r=a.a,q=0,p=0,o=0,n=0,m=0,l=0;a.b<s;){k=a.B()
switch(k>>>3){case 1:q=a.B()
break
case 2:j=a.ak(0)
i=a.b
h=A.ck(r,i,i+j)
a.b+=j
f=h
break
case 3:p=a.B()
break
case 4:o=a.B()
break
case 5:g=a.B()
n=(g&1)===0?B.a.u(g,2):B.a.u(-(g+1),2)
break
case 6:g=a.B()
m=(g&1)===0?B.a.u(g,2):B.a.u(-(g+1),2)
break
case 7:l=a.B()
break
default:a.V(0,k&7)}}return new A.aV(q,f,p,o,n,m,l)},
aV:function aV(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
eN:function eN(a,b,c){this.a=a
this.b=b
this.c=c},
jE:function jE(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.r=f
_.w=g
_.x=h
_.y=i
_.z=j
_.Q=null},
jF:function jF(a,b){this.a=a
this.b=b},
tx(a,b,c,d,e,f){var s,r,q,p,o,n,m,l,k,j,i
for(s=e.b,r=e.a,q=f.length,p=a.$flags|0,o=0;o<s;++o){n=((d+o)*b+c)*4
m=o*r
for(l=0;l<r;++l,++m,n+=4){if(!(m>=0&&m<q))return A.a(f,m)
k=f[m]
p&2&&A.q(a)
j=a.length
if(!(n>=0&&n<j))return A.a(a,n)
a[n]=k
i=n+1
if(!(i<j))return A.a(a,i)
a[i]=k
i=n+2
if(!(i<j))return A.a(a,i)
a[i]=k
i=n+3
if(!(i<j))return A.a(a,i)
a[i]=k}}},
fS:function fS(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
bA:function bA(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
jG:function jG(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
jJ:function jJ(){},
jI:function jI(){},
jH:function jH(a,b,c){this.a=a
this.b=b
this.c=c},
fT:function fT(a,b){this.a=a
this.$ti=b},
fa(a,b,c){return A.AZ(a,b,c)},
AZ(d0,d1,d2){var s=0,r=A.O(t.H),q,p=2,o=[],n=[],m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9
var $async$fa=A.P(function(d3,d4){if(d3===1){o.push(d4)
s=p}for(;;)switch(s){case 0:c9=A.b([],t.bs)
if(1>=d0.length){q=A.a(d0,1)
s=1
break}b2=d0[1]
b2.toString
b2=J.D(t.j.a(b2))
b3=t.p
while(b2.k()){b4=b2.gl()
b4.toString
c9.push(b3.a(b4))}if(2>=d0.length){q=A.a(d0,2)
s=1
break}b2=t.g.a(d0[2])
b3=t.S
m=new A.jG(A.tu(c9,b2==null?null:J.bd(b2,t.N)),A.u(b3,t.ju),A.u(b3,t.hY),A.u(t.kT,t.dL))
b2=new A.cp(A.bB(d2,"stream",t.K))
p=3
c9=t.W,b5=t.jv
case 6:s=8
return A.B(b2.k(),$async$fa)
case 8:if(!d4){s=7
break}l=b2.gl()
b6=l
b6.toString
k=A.yA(c9.a(b6))
j=null
i=!1
h=null
g=!1
f=null
e=!1
d=null
c=!1
b=null
b6=k instanceof A.hT
if(b6){if(i)b7=j
else{i=!0
b8=k.a
j=b8
b7=b8}b=b7}if(b6){b6=b
m.d.U(0,b6)
s=6
break}a=null
a0=null
b6=k instanceof A.hH
if(b6){if(g)b9=h
else{g=!0
c0=k.a
h=c0
b9=c0}a=b9
if(e)c1=f
else{e=!0
c2=k.b
f=c2
c1=c2}a0=c1}if(b6){b6=m.b
c3=b6.h(0,a)
if(c3==null){c3=A.u(b3,b5)
b6.m(0,a,c3)}a1=c3
for(b6=a0,c4=b6.length,c5=0;c5<b6.length;b6.length===c4||(0,A.i)(b6),++c5){a2=b6[c5]
J.fh(a1,a2.a,a2)}s=6
break}a3=null
a4=null
a5=null
a6=null
a7=null
b6=k instanceof A.hS
if(b6){if(c)c6=d
else{c=!0
c7=k.a
d=c7
c6=c7}a3=c6
if(g)b9=h
else{g=!0
c0=k.b
h=c0
b9=c0}a4=b9
a5=k.c
a6=k.d
if(e)c1=f
else{e=!0
c2=k.e
f=c2
c1=c2}a7=c1}if(b6){d1.$1([a3,A.zg(m.kb(a4,a5,a6,a7))])
s=6
break}a8=null
a9=null
b0=null
b6=k instanceof A.hP
if(b6){if(c)c6=d
else{c=!0
c7=k.a
d=c7
c6=c7}a8=c6
if(i)b7=j
else{i=!0
b8=k.b
j=b8
b7=b8}a9=b7
b0=k.c}s=b6?9:10
break
case 9:b1=A.z8(m,a9,b0)
b6=a8
c4=b1
s=11
return A.B(A.iy(b1.c,b1.a,b1.b),$async$fa)
case 11:c8=d4
d1.$1([b6,c4.a,c4.b,c8,c4.d])
s=6
break
case 10:s=6
break
case 7:n.push(5)
s=4
break
case 3:n=[2]
case 4:p=2
s=12
return A.B(b2.ae(),$async$fa)
case 12:s=n.pop()
break
case 5:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$fa,r)},
z8(a,b,c){var s,r
try{s=a.k6(b,c)
return s}catch(r){s=new Uint8Array(4)
return new A.fS(1,1,s,new Float64Array(0))}},
yA(a){var s,r,q,p,o=J.l(a)
switch(o.h(a,0)){case"d":s=o.h(a,1)
s.toString
A.H(s)
r=A.v_(a,2)
o=o.h(a,9)
o.toString
o=new A.hP(s,r,t.J.a(o))
break
case"s":s=o.h(a,1)
s.toString
A.H(s)
r=o.h(a,2)
r.toString
A.H(r)
q=o.h(a,3)
q.toString
A.H(q)
p=J.j(o.h(a,4),1)
o=o.h(a,5)
o.toString
o=new A.hS(s,r,q,p,t.J.a(o))
break
case"f":o=new A.hT(A.v_(a,1))
break
case"p":s=o.h(a,1)
s.toString
A.H(s)
o=o.h(a,2)
o.toString
o=new A.hH(s,A.zf(t.j.a(o)))
break
default:o=null
break}return o},
zg(a){var s,r,q,p,o=[]
for(s=a.length,r=t.G,q=0;q<a.length;a.length===s||(0,A.i)(a),++q){p=a[q]
o.push(A.b([p.a,p.b,p.c,p.d,p.e,p.f,p.r],r))}return o},
zf(a){var s,r,q,p,o,n,m,l,k,j,i,h=A.b([],t.x)
for(s=J.bd(a,t.W),r=s.$ti,s=new A.ad(s,s.gi(0),r.j("ad<y.E>")),q=t.p,r=r.j("y.E");s.k();){p=s.d
if(p==null)p=r.a(p)
o=J.l(p)
n=o.h(p,0)
n.toString
A.H(n)
m=o.h(p,1)
m.toString
q.a(m)
l=o.h(p,2)
l.toString
A.H(l)
k=o.h(p,3)
k.toString
A.H(k)
j=o.h(p,4)
j.toString
A.H(j)
i=o.h(p,5)
i.toString
A.H(i)
p=o.h(p,6)
p.toString
h.push(new A.aV(n,m,l,k,j,i,A.H(p)))}return h},
v_(a,b){var s,r,q,p,o,n=J.l(a),m=n.h(a,b)
m.toString
A.H(m)
s=n.h(a,b+1)
s.toString
A.H(s)
r=J.j(n.h(a,b+2),1)
q=n.h(a,b+3)
q.toString
A.H(q)
p=n.h(a,b+4)
p.toString
A.H(p)
o=n.h(a,b+5)
o.toString
A.H(o)
n=n.h(a,b+6)
n.toString
return new A.id([p,q,r,A.H(n),o,m,s])},
ni:function ni(){},
hP:function hP(a,b,c){this.a=a
this.b=b
this.c=c},
hS:function hS(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
hT:function hT(a){this.a=a},
hH:function hH(a,b){this.a=a
this.b=b},
Ag(a){var s
for(s=new A.cM(a);s.k();)if(A.vd(s.d))return!0
return!1},
vd(a){var s=!0
if(!(a>=4352&&a<=4607))if(!(a>=11904&&a<=12255))if(!(a>=12272&&a<=12351))if(!(a>=12352&&a<=12799))if(!(a>=12800&&a<=19903))if(!(a>=19968&&a<=40959))if(!(a>=40960&&a<=42191))if(!(a>=43360&&a<=43391))if(!(a>=44032&&a<=55295))if(!(a>=63744&&a<=64255))if(!(a>=65040&&a<=65055))if(!(a>=65072&&a<=65103))if(!(a>=65280&&a<=65519))s=a>=131072&&a<=262143
return s},
A5(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=A.b([],t.u)
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.i)(a),++r)g.push(A.vd(a[r]))
q=new A.ow(g,a)
for(p=0;p<a.length;++p){if(!q.$1(p))continue
o=p
for(;;){n=o+1
if(!(n<a.length&&q.$1(n)))break
o=n}m=B.c.I(a,p,n)
l=B.c.aa(m,new A.ot())&&B.c.a4(m,new A.ou())
k=m.length<=3&&B.c.a4(m,new A.ov())
if(l||k)for(j=p;j<=o;++j){if(!(j>=0&&j<a.length))return A.a(a,j)
s=a[j]
i=!0
if(!(s>=1424&&s<=2303))if(!(s>=2304&&s<=3583))if(!(s>=3840&&s<=4095))if(!(s>=4096&&s<=4255))if(!(s>=6016&&s<=6143))if(!(s>=64285&&s<=65023))i=s>=65136&&s<=65279
if(!i){i=$.iB()
s=A.G(s)
if(!i.b.test(s)){s=$.rZ()
if(!(j<a.length))return A.a(a,j)
i=A.G(a[j])
s=s.b.test(i)}else s=!0}else s=!1
if(!(j<g.length))return A.a(g,j)
g[j]=s}p=o}for(j=0;j<a.length;++j){h=B.ab.h(0,a[j])
s=g.length
if(!(j<s))return A.a(g,j)
if(g[j]||h==null)continue
if(j!==0){i=j-1
if(!(i>=0&&i<s))return A.a(g,i)
i=g[i]}else i=!0
if(i)if(j!==a.length-1){i=j+1
if(!(i<s))return A.a(g,i)
i=g[i]
s=i}else s=!0
else s=!1
if(s){g[j]=!0
if(!(j<a.length))return A.a(a,j)
a[j]=h}}return g},
AF(a){var s,r,q,p=A.T(new A.ap(A.BY(a)),t.L.j("k.E")),o=A.A5(p),n=A.b([],t.cd)
for(s=0,r=0;q=p.length,r<q;++r){if(!(r<o.length))return A.a(o,r)
if(o[r]){if(s<r)n.push(new A.f(A.aQ(p,s,r),!1))
if(!(r<p.length))return A.a(p,r)
n.push(new A.f(A.G(p[r]),!0))
s=r+1}}if(s<q)n.push(new A.f(A.aQ(p,s,null),!1))
return n},
v9(a){var s=!0
if(!(a>=48&&a<=57))if(!(a>=65&&a<=90))if(!(a>=97&&a<=122))s=a>=192&&a<=591
return s},
BY(a){var s,r,q,p,o,n,m,l=A.T(new A.ap(a),t.L.j("k.E")),k=A.b([],t.t)
for(s=0;s<l.length;s=o){r=B.ab.h(0,l[s])
if(s>0){q=s-1
if(!(q<l.length))return A.a(l,q)
p=l[q]}else p=null
o=s+1
n=o<l.length?l[o]:null
if(n==null||!A.v9(n)||B.ab.H(n))m=p==null||!A.v9(p)||B.ab.H(p)
else m=!1
if(r!=null&&m)q=r
else{if(!(s<l.length))return A.a(l,s)
q=l[s]}k.push(q)}return A.aQ(k,0,null)},
ow:function ow(a,b){this.a=a
this.b=b},
ot:function ot(){},
ou:function ou(){},
ov:function ov(){},
BD(a){var s,r,q,p,o=A.b([],t.m1)
for(s=0,r=1,q=0;q<a.length;++q){p=A.ba(B.bW,a[q])
if(p===1||p===2||p===r)continue
if(r===1){r=p
continue}o.push(new A.em(s,q,r))
r=p
s=q}if(J.iE(a))o.push(new A.em(s,a.length,r))
return o},
Br(a){var s,r
if(!(a<175))return A.a(B.D,a)
s=B.D[a]
A:{if("Zyyy"===s||"Zinh"===s||"Zzzz"===s){r=B.a7
break A}if("Hira"===s||"Kana"===s||"Hrkt"===s){r=B.cu
break A}if("Laoo"===s){r=B.cG
break A}if("Yiii"===s){r=B.cE
break A}if("Nkoo"===s){r=B.cK
break A}if("Vaii"===s){r=B.cz
break A}if("Deva"===s){r=B.ch
break A}if("Beng"===s){r=B.cg
break A}if("Guru"===s){r=B.ct
break A}if("Gujr"===s){r=B.cs
break A}if("Orya"===s){r=B.cB
break A}if("Taml"===s){r=B.cI
break A}if("Telu"===s){r=B.cH
break A}if("Knda"===s){r=B.cv
break A}if("Mlym"===s){r=B.cx
break A}if("Mymr"===s){r=B.cy
break A}r=A.b([s.toLowerCase()],t.s)
break A}r=A.T(r,t.N)
r.push("DFLT")
r.push("dflt")
r.push("latn")
return r},
em:function em(a,b,c){this.a=a
this.b=b
this.c=c},
y0(a,b){var s,r,q,p,o,n,m,l,k,j=a.length,i=A.aa(j,0,!1,t.S)
for(s=-1,r=0,q=0;p=a.length,q<p;++q){o=A.vx(a[q].a)
A:{if(1===o){p=-1
break A}if(4===o){p=1
break A}if(3===o){p=2
break A}if(2===o||5===o){p=3
break A}if(6===o){p=4
break A}if(7===o){p=5
break A}p=0
break A}if(p<0)continue
if(!(r>=0&&r<7))return A.a(B.aW,r)
n=B.aW[r][p]
p=n.a
if(p!==0&&s>=0){if(!(s>=0&&s<j))return A.a(i,s)
i[s]=p}if(!(q<j))return A.a(i,q)
i[q]=n.b
r=n.c
s=q}for(q=0;q<p;++q){if(!(q<j))return A.a(i,q)
m=i[q]
if(m!==0){l=a[q]
k=l.c
if(!(m<b.length))return A.a(b,m)
l.c=(k|b[m])>>>0}}},
yy(a,b,c){var s
if(!(b<175))return A.a(B.D,b)
s=new A.i5(B.eW.t(0,B.D[b]))
s.hp(a,b,c,{})
return s},
uw(a,b){var s,r,q
for(s=a.length,r=0;r<s;++r){q=a[r]
if(q.a===b)return q.e}return 0},
uv(a,b,c,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=A.b([],t.jn)
for(s=t.cF,r=0;r<a1;++r)d.push(A.b([],s))
q=a.kw(b)
if(q==null)return d
p=new A.na(a,a0,d,a1)
o=q.b
if(o!=null){n=a.fF(o)
p.$4(o,B.c.fH(c,new A.nb(n),new A.nc(n)).b,1,!0)}for(s=c.length,m=q.a,l=0;l<c.length;c.length===s||(0,A.i)(c),++l){k=c[l]
j=B.c.fH(m,new A.nd(a,k),new A.ne())
if(j<0)continue
p.$4(j,k.b,k.e,!k.d)}for(s=d.length,l=0;l<d.length;d.length===s||(0,A.i)(d),++l){i=d[l]
B.c.au(i,new A.nf())
for(h=i.length-1;h>0;h=g){g=h-1
m=i.length
if(!(g<m))return A.a(i,g)
f=i[g]
if(!(h<m))return A.a(i,h)
e=i[h]
if(f.a!==e.a)continue
f.b=(f.b|e.b)>>>0
f.c=B.a5.dM(f.c,e.c)
f.d=B.a5.dM(f.d,e.d)
B.c.cs(i,h)}}return d},
lb:function lb(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
hj:function hj(a,b){this.a=a
this.b=b},
ld:function ld(){},
bZ:function bZ(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=0},
c_:function c_(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
i5:function i5(a){var _=this
_.a=a
_.f=_.e=_.d=_.c=$},
ng:function ng(a,b){this.a=a
this.b=b},
nh:function nh(a){this.a=a},
na:function na(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
nb:function nb(a){this.a=a},
nc:function nc(a){this.a=a},
nd:function nd(a,b){this.a=a
this.b=b},
ne:function ne(){},
nf:function nf(){},
ba(a,b){var s,r,q,p,o=a.length,n=(o/3|0)-1
for(s=0;s<=n;){r=B.a.L(s+n,1)
q=r*3
if(!(q<o))return A.a(a,q)
if(b<a[q])n=r-1
else{p=q+1
if(!(p<o))return A.a(a,p)
if(b>a[p])s=r+1
else{p=q+2
if(!(p<o))return A.a(a,p)
return a[p]}}}return 0},
f9(a,b,c){var s,r,q,p,o=a.length,n=B.a.O(o,b)-1
for(s=0;s<=n;){r=B.a.L(s+n,1)
q=r*b
if(!(q<o))return A.a(a,q)
p=a[q]
if(c<p)n=r-1
else if(c>p)s=r+1
else return q}return-1},
B6(a){var s=A.ba(B.a6,a)
return s>=1&&s<=3},
vx(a){var s,r=A.ba(B.bR,a)
if(r===8)return 0
if(r!==0)return r
s=A.ba(B.a6,a)
return s===1||s===3||s===5?1:0},
AC(a){var s,r,q,p,o=a-44032
if(o>=0&&o<11172){s=B.a.N(o,28)
return s!==0?new A.f(a-s,4519+s):new A.f(4352+B.a.u(o,588),4449+B.a.u(B.a.N(o,588),28))}r=A.f9(B.U,3,a)
if(r<0)q=null
else{q=r+1
if(!(q<6243))return A.a(B.U,q)
q=B.U[q]
p=r+2
if(!(p<6243))return A.a(B.U,p)
p=new A.f(q,B.U[p])
q=p}return q},
At(a,b){var s,r,q,p,o,n,m,l,k,j=a-4352,i=b-4449
if(j>=0&&j<19&&i>=0&&i<21)return 44032+(j*21+i)*28
s=a-44032
r=b-4519
if(s>=0&&s<11172&&B.a.N(s,28)===0&&r>0&&r<28)return a+r
for(q=0,p=960;q<=p;){o=B.a.L(q+p,1)
n=o*3
if(!(n<2883))return A.a(B.O,n)
m=B.O[n]
l=n+1
if(!(l<2883))return A.a(B.O,l)
k=B.O[l]
if(a>=m)l=a===m&&b<k
else l=!0
if(l)p=o-1
else if(a>m||b>k)q=o+1
else{l=n+2
if(!(l<2883))return A.a(B.O,l)
return B.O[l]}}return null},
a6:function a6(a,b){this.a=a
this.b=b},
wp(a,b){var s=t.p3,r=t.W
s=new A.fk(a,b,A.ub(t.X),new A.eh(null),A.u(t.S,s),A.u(s,r),A.u(s,r),A.u(s,t.mm),A.aN(s),A.aN(s),A.b([],t.s),A.u(t.N,t.jR))
s.hh(a,b,B.aL)
return s},
fk:function fk(a,b,c,d,e,f,g,h,i,j,k,l){var _=this
_.a=a
_.b=b
_.e=_.d=$
_.f=c
_.r=d
_.w=e
_.x=f
_.y=g
_.z=h
_.Q=i
_.as=j
_.at=k
_.ax=null
_.ch=_.ay=!1
_.CW=l},
iP:function iP(){},
iQ:function iQ(a){this.a=a},
iK:function iK(a,b){this.a=a
this.b=b},
iL:function iL(a,b){this.a=a
this.b=b},
iM:function iM(){},
iN:function iN(){},
iI:function iI(a,b){this.a=a
this.b=b},
iJ:function iJ(a){this.a=a},
iG:function iG(){},
iH:function iH(){},
iO:function iO(){},
wv(a8,a9){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2=a9.length,a3=a2/12|0,a4=a3*4,a5=new Float32Array(a4),a6=new Float32Array(256),a7=new Int32Array(256)
for(s=a8.length,r=0;r<a3;++r){q=r*12
p=q+4
if(!(p<a2))return A.a(a9,p)
o=B.b.D(a9[p])
p=q+5
if(!(p<a2))return A.a(a9,p)
for(p=o+B.b.D(a9[p]),n=o,m=1/0,l=1/0,k=-1/0,j=-1/0;n<p;++n){i=n*4
if(!(i>=0&&i<s))return A.a(a8,i)
h=a8[i]
m=Math.min(m,h)
k=Math.max(k,h);++i
if(!(i<s))return A.a(a8,i)
i=a8[i]
l=Math.min(l,i)
j=Math.max(j,i)}p=r*4
if(!(p<a4))return A.a(a5,p)
a5[p]=m
i=p+1
if(!(i<a4))return A.a(a5,i)
a5[i]=l
i=p+2
if(!(i<a4))return A.a(a5,i)
a5[i]=k
p+=3
if(!(p<a4))return A.a(a5,p)
a5[p]=j
g=B.b.J(l/4096*16)
if(g<0)f=0
else f=g>=16?15:g
p=j/4096*16
i=k/4096*16
h=m/4096*16
for(;;){g=B.b.J(p)
if(g<0)e=0
else e=g>=16?15:g
if(!(f<=e))break
g=B.b.J(h)
if(g<0)d=0
else d=g>=16?15:g
e=f*16
for(;;){g=B.b.J(i)
if(g<0)c=0
else c=g>=16?15:g
if(!(d<=c))break
g=e+d
if(!(g>=0&&g<256))return A.a(a7,g)
a7[g]=a7[g]+1
c=a6[g]
if(!(q<a2))return A.a(a9,q)
a6[g]=Math.max(c,a9[q]);++d}++f}}b=new Float32Array(257)
for(g=0;g<256;g=a){a=g+1
b[a]=b[g]+a7[g]}a2=B.b.D(b[256])
a0=new Float32Array(a2)
a1=new Int32Array(256)
for(r=0;r<a3;++r){s=r*4
p=s+1
if(!(p<a4))return A.a(a5,p)
g=B.b.J(a5[p]/4096*16)
if(g<0)f=0
else f=g>=16?15:g
p=s+3
if(!(p<a4))return A.a(a5,p)
i=s+2
for(;;){g=B.b.J(a5[p]/4096*16)
if(g<0)h=0
else h=g>=16?15:g
if(!(f<=h))break
if(!(s<a4))return A.a(a5,s)
g=B.b.J(a5[s]/4096*16)
if(g<0)d=0
else d=g>=16?15:g
if(!(i<a4))return A.a(a5,i)
h=f*16
for(;;){g=B.b.J(a5[i]/4096*16)
if(g<0)e=0
else e=g>=16?15:g
if(!(d<=e))break
g=h+d
if(!(g>=0&&g<257))return A.a(b,g)
e=B.b.D(b[g])
if(!(g<256))return A.a(a1,g)
c=a1[g]
a1[g]=c+1
c=e+c
if(!(c>=0&&c<a2))return A.a(a0,c)
a0[c]=r;++d}++f}}return new A.iU(a5,b,a0,a6)},
iU:function iU(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
ft:function ft(a,b,c){this.a=a
this.b=b
this.c=c},
bn:function bn(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=""
_.as=_.Q=null},
c7:function c7(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.f=_.e=!1},
xJ(a,b){var s,r,q,p,o,n,m,l,k,j=A.b([],t.dG)
for(s=b.d.ga6(),s=s.gn(s),r=t.j,q=t.s,p=t.G;s.k();){o=s.gl()
n=o.a
m=o.b
o=new A.io(n)
m=r.b(m)?m:B.a8
l=J.l(m)
k=l.gC(m)?null:l.gq(m)
o.b=A.t(l.gi(m)>1?l.h(m,1):null)
o.c=A.t(typeof k=="string"?A.b([k,A.b(["accumulated"],q),A.b(["get",n],q)],p):k)
j.push(o)}j=new A.kV(b,j,new A.x(B.f,B.f),A.u(t.S,t.el))
j.hi(a,b)
return j},
j_:function j_(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
io:function io(a){this.a=a
this.c=this.b=$},
bG:function bG(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=null
_.f=0},
kV:function kV(a,b,c,d){var _=this
_.a=a
_.b=$
_.c=b
_.d=c
_.e=1
_.f=d},
kX:function kX(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
kW:function kW(a){this.a=a},
tf(a){return B.a.E(B.b.J(a/64),-8,71)+8},
j0:function j0(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
wT(a,b,c){var s,r,q,p,o,n,m,l=A.tR(b,new A.j8(a),t.i),k=new A.j7(a,l),j=A.aa(b,!1,!1,t.y),i=b-1,h=0
for(;;){if(h<b)s=!k.$2(h===0?i:h-1,h)
else s=!1
if(!s)break;++h}if(h===b)return j
for(i=4*c,r=0;r<b;r=n){s=h+r
q=B.a.N(s,b)
if(!(q>=0&&q<l.length))return A.a(l,q)
p=l[q]
o=1
for(;;){n=r+o
if(n<b){q=s+o
q=!k.$2(B.a.N(q-1,b),B.a.N(q,b))}else q=!1
if(!q)break
q=B.a.N(s+o,b)
if(!(q>=0&&q<l.length))return A.a(l,q)
p+=l[q];++o}if(p<i)for(m=r;m<n;++m){s=B.a.N(h+m,b)
if(!(s>=0&&s<b))return A.a(j,s)
j[s]=!0}}return j},
wU(a,b,c,d){var s,r=32*c,q=B.b.J(a/r+0.5),p=B.b.J(b/r+0.5),o=B.a.N(B.a.u((B.b.J(a/c)-q*32+16)*37+(B.b.J(b/c)-p*32+16)*101+B.b.M(d)*59,3),64),n=new A.j9(r),m=n.$1(q),l=B.a.N(o,8)
if(typeof m!=="number")return m.af()
n=n.$1(p)
s=B.a.u(o,8)
if(typeof n!=="number")return n.af()
return new A.f(m+l*4,n+s*4)},
rf(a,b){var s
if(a===0&&b===0)return 0
s=B.b.M(Math.atan2(b,a)/6.283185307179586*1020)
return(s<0?s+1020:s)+1},
yh(a,b,c,d,e){var s,r,q,p=new A.mz()
if(p.$1(a)||p.$1(b)||p.$1(c)||p.$1(d))return 0
s=c-a
r=d-b
q=B.b.M(Math.sqrt(s*s+r*r)/e*2)
return q>511?0:Math.max(q,1)*2},
re(a,b){var s=new A.my(),r=s.$1(a)
s=s.$1(b)
if(typeof s!=="number")return s.ap()
if(typeof r!=="number")return r.af()
return r+s*2048},
fs:function fs(a,b,c,d,e,f,g,h,i,j,k){var _=this
_.f=a
_.r=b
_.w=c
_.x=d
_.y=e
_.z=f
_.Q=g
_.as=h
_.a=i
_.b=j
_.e=k},
fM:function fM(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=$
_.z=j
_.Q=k
_.as=l
_.at=m
_.ax=n
_.ay=o
_.ch=p
_.CW=q},
je:function je(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
j8:function j8(a){this.a=a},
j7:function j7(a,b){this.a=a
this.b=b},
j9:function j9(a){this.a=a},
jb:function jb(a){this.a=a},
jc:function jc(a,b,c){this.a=a
this.b=b
this.c=c},
jd:function jd(a,b){this.a=a
this.b=b},
ja:function ja(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
j5:function j5(a,b){this.a=a
this.b=b},
j6:function j6(a,b,c){this.a=a
this.b=b
this.c=c},
ex:function ex(a,b,c){var _=this
_.a=a
_.b=b
_.e=_.d=_.c=0
_.f=c},
mz:function mz(){},
my:function my(){},
tr(a,b,c,d,e,f){var s,r=A.b([],t.hu),q=A.b([],t.r),p=c!=null,o=b==null,n=Math.min(128,(o?128:b)*4096/512)
o=o?128:b
s=d==null?null:A.oI(d)
o=new A.bK(f,e,s,new A.x(B.f,B.f),r,p,q,n,o*4096/512)
o.en(a)
if(p)o.x=A.xJ(q,c)
return o},
x0(a){var s,r,q=a.length,p=new Float64Array(q)
for(s=0;s<q;s+=2){p[s]=(a[s]+180)/360
r=s+1
if(!(r<q))return A.a(a,r)
p[r]=A.ts(a[r])}return p},
tt(a){var s,r,q,p,o,n,m,l,k,j=A.b([],t.w)
for(s=0;s<a.length;++s){r=a[s]
q=r.length
if(q<6)continue
if(A.x_(r)>0!==(s===0))for(p=q-2,q=r.$flags|0,o=0;o<p;o+=2,p-=2){n=r[o]
m=o+1
l=r[m]
k=r[p]
q&2&&A.q(r)
r[o]=k
k=p+1
r[m]=r[k]
r[p]=n
r[k]=l}j.push(r)}return j},
x_(a){var s,r,q,p,o,n,m=a.length,l=m-2
if(!(l>=0))return A.a(a,l)
s=a[l]
l=m-1
if(!(l>=0))return A.a(a,l)
r=a[l]
for(q=0,p=0;p<m;p+=2,r=o,s=n){l=p+1
if(!(l<m))return A.a(a,l)
o=a[l]
n=a[p]
q+=s*o-n*r}return q},
fQ(a){var s,r,q,p,o,n,m,l,k=J.l(a),j=k.gi(a)*2,i=new Float64Array(j)
for(k=k.gn(a),s=t.j,r=0;k.k();){q=k.gl()
if(!s.b(q)||J.J(q)<2)continue
p=J.l(q)
o=p.gi(q)>=2
if(o){n=p.h(q,0)
m=p.h(q,1)}else{n=null
m=null}if(!o)throw A.h(A.aW("Pattern matching error"))
if(typeof n!="number"||typeof m!="number")continue
l=r+1
if(!(r<j))return A.a(i,r)
i[r]=(n+180)/360
r=l+1
p=A.ts(m)
if(!(l<j))return A.a(i,l)
i[l]=p}return r===j?i:A.aH(i,0,r)},
ts(a){var s,r=Math.sin(a*3.141592653589793/180),q=0.5-0.25*Math.log((1+r)/(1-r))/3.141592653589793
if(isNaN(q))s=r>0?0:1
else s=B.b.E(q,0,1)
return s},
bK:function bK(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=0
_.d=c
_.e=d
_.f=e
_.r=f
_.w=g
_.x=null
_.y=h
_.z=i},
jr:function jr(a,b,c){this.a=a
this.b=b
this.c=c},
jq:function jq(a){this.a=a},
js:function js(a,b){this.a=a
this.b=b},
hR:function hR(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
hZ:function hZ(a){this.a=a},
du:function du(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
jP(a){var s,r=A.tA((a- -8192)*8)
if(r<1)s=1
else s=r>131070?131070:r
return s},
tA(a){return a<0?-B.b.D(0.5-a):B.b.D(a+0.5)},
ju(a,b,c){var s,r=new Float32Array(b*a),q=b>65535
if(q)s=null
else s=new Uint16Array(c)
q=q?c:0
return new A.jt(a,r,s,new Uint32Array(q))},
jO:function jO(){},
jt:function jt(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.f=_.e=0},
e0(a,b){return A.tB(a)+A.tB(b)*4096},
tB(a){var s,r=A.tA(a*128)+2048
if(r<0)s=0
else s=r>4095?4095:r
return s},
tC(a){var s,r,q,p,o,n,m,l
A:{s=a instanceof A.br
r=null
q=!1
if(s){p=a.cx==null
if(p){r=!a.dx
q=r}o=p}else{p=null
o=!1}if(q){q=0
break A}if(s)q=o?r:!a.dx
else q=!1
if(q){q=2
break A}if(a instanceof A.bF){q=3
break A}if(a instanceof A.cA){q=6
break A}q=a instanceof A.bN
n=null
m=!1
l=!1
if(q)if(s?p:a.cy==null){n=a.id==null
l=n
m=!0}if(l){q=1
break A}if(q)l=m?n:a.id==null
else l=!1
if(l){q=4
break A}if(q){q=5
break A}q=-1
break A}return q},
x6(b5,b6,b7,b8,b9,c0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4=A.u(t.S,t.n7)
for(s=b6.length,r=t.l,q=0;q<b6.length;b6.length===s||(0,A.i)(b6),++q){p=b6[q]
if(p.c.b!==0){o=p.a
n=b4.h(0,o)
if(n==null){n=A.b([],r)
b4.m(0,o,n)
o=n}else o=n
o.push(p)}}m=A.aN(t.kY)
for(s=b5.ch,r=s.length,o=b5.ay,n=b7===0,l=0,k=0,j=0,i=!1,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){h=s[q]
g=A.tC(h)
f=h.b
e=b4.h(0,f)
if(g<0||e==null)continue
for(d=e.length,c=0,b=0;b<d;++b)c+=B.a.u(e[b].c.b,2)
d=g!==1
if(!d||g===4||g===5)a=B.e9
else if(g===3||g===6)a=B.e8
else{a0=new A.f(1,h instanceof A.br&&h.db!=null?5:3)
a=a0}l+=c*a.a
k+=c*a.b
if(g===0&&n&&c<=512&&h instanceof A.br&&h.db!=null){m.A(0,h)
j+=c}if(!(f>=0&&f<o.length))return A.a(o,f)
a1=o[f]
f=!1
if(!d||g===4||g===5)if(a1.w)if(!a1.y){if(h instanceof A.bN)if(h.id!=null)f=h.dy!=null||h.fx.length!==0}else f=!0
i=B.a5.dP(i,f)}if(l===0)return null
a2=l>65535||l+j*4<=65535
if(a2){r=j*4
l+=r
k+=r}r=A.b([],t.cm)
n=A.b([],t.t)
f=A.b([],t.ny)
d=A.ju(i?5:4,l,k)
a3=new A.nz(i,b8,b9,d,r,n,f,new A.e7(t.ht))
a4=new A.x(B.f,B.f)
a4.a=c0
f=s.length+1
a5=new Int32Array(f)
for(r=b7>0,n=4096/b7,a6=0;a0=s.length,a6<a0;++a6){a0=d.f
if(!(a6<f))return A.a(a5,a6)
a5[a6]=a0
h=s[a6]
g=A.tC(h)
if(g<0)continue
a0=h.b
if(!(a0>=0&&a0<o.length))return A.a(o,a0)
a1=o[a0]
a0=b4.h(0,a0)
if(a0==null)a0=B.cm
a7=a0.length
a8=g!==3
a9=g===6
b0=g!==1
b1=g!==4
b2=g===5
q=0
for(;q<a0.length;a0.length===a7||(0,A.i)(a0),++q){p=a0[q]
if(!a8||a9)a3.kL(a6,g,h,p,a4)
else{if(r)b3=!(!b0||!b1||b2)
else b3=!1
if(b3)a3.jZ(a6,g,a1,p,n)
else a3.hc(a6,g,h,a1,p)}}if(a2&&m.t(0,h))a3.ku(a6)}s=d.f
if(!(a0<f))return A.a(a5,a0)
a5[a0]=s
return a3.ke(a5)},
x5(a){var s=!1
if(a instanceof A.bN)if(a.id!=null)s=a.dy!=null||a.fx.length!==0
return s},
jQ:function jQ(a,b,c,d,e,f,g,h){var _=this
_.f=a
_.r=b
_.w=c
_.x=d
_.y=e
_.a=f
_.b=g
_.e=h},
nz:function nz(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.Q=_.z=_.y=_.x=0
_.ax=_.at=_.as=!1
_.ay=null},
nA:function nA(a){this.a=a},
iq:function iq(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j},
k1:function k1(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=!1
_.e=d},
k2:function k2(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
vz(a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=A.b([],t.k9),c=t.N,b=t.S,a=A.u(c,b),a0=A.u(c,b),a1=new A.qr()
for(c=J.D(a2),b=t.Y;c.k();){s=c.gl()
r=A.b([B.c.gq(s.x)],b)
q=s.c
p=a1.$3$end(q,B.c.gq(r),!1)
o=a1.$3$end(q,B.c.gF(r),!0)
n=a0.h(0,p)
m=a.h(0,o)
l=n!=null
if(l&&m!=null&&n!==m){s=d.length
if(n>>>0!==n||n>=s)return A.a(d,n)
l=d[n]
l.toString
if(m>>>0!==m||m>=s)return A.a(d,m)
s=d[m]
s.toString
l=l.b
B.c.v(l,r)
B.c.v(l,s.b)
if(m>>>0!==m||m>=d.length)return A.a(d,m)
d[m]=null
a0.U(0,p)
a.U(0,o)
a0.m(0,a1.$3$end(q,B.c.gF(l),!0),n)}else if(l){if(n>>>0!==n||n>=d.length)return A.a(d,n)
B.c.v(d[n].b,r)
a0.U(0,p)
a0.m(0,o,n)}else if(m!=null){if(m>>>0!==m||m>=d.length)return A.a(d,m)
B.c.fL(d[m].b,0,r)
a.U(0,o)
a.m(0,p,m)}else{d.push(new A.f(s,r))
a.m(0,p,d.length-1)
a0.m(0,o,d.length-1)}}c=A.b([],t.d)
for(s=d.length,q=t.k,l=t.iu,k=0;k<d.length;d.length===s||(0,A.i)(d),++k){j=d[k]
if(q.b(j)){i=j.a
h=A.b([A.zB(l.a(j.b))],b)
g=i.x
f=A.a2(g)
e=new A.bT(g,1,null,f.j("bT<1>"))
e.dW(g,1,null,f.c)
B.c.v(h,e)
i.x=h
c.push(i)}}return c},
zB(a){var s,r,q,p,o,n=J.l(a)
if(n.gi(a)===1)return n.gq(a)
s=A.T(n.gq(a),t.i)
for(n=n.V(a,1),r=n.$ti,n=new A.ad(n,n.gi(0),r.j("ad<a0.E>")),r=r.j("a0.E");n.k();){q=n.d
if(q==null)q=r.a(q)
p=A.aJ(q)
o=new A.bT(q,2,null,p.j("bT<y.E>"))
o.dW(q,2,null,p.j("y.E"))
B.c.v(s,o)}return new Float32Array(A.N(s))},
Aq(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=4096,f={},e=new A.oG(),d=A.b([],t.Y)
f.a=null
s=new A.oF(f,d)
for(r=a.length,q=t.n,p=2;p<r;p+=2){o=a[p-2]
n=a[p-1]
m=a[p]
l=p+1
if(!(l<r))return A.a(a,l)
k=a[l]
l=o<0
if(l&&m<0)continue
if(l){n=e.$1(n+(k-n)*((0-o)/(m-o)))
o=0}else if(m<0){k=e.$1(n+(k-n)*((0-o)/(m-o)))
m=0}l=n<0
if(l&&k<0)continue
if(l){o=e.$1(o+(m-o)*((0-n)/(k-n)))
n=0}else if(k<0){m=e.$1(o+(m-o)*((0-n)/(k-n)))
k=0}l=o>=4096
if(l&&m>=4096)continue
if(l){n=e.$1(n+(k-n)*((4096-o)/(m-o)))
o=g}else if(m>=4096){k=e.$1(n+(k-n)*((4096-o)/(m-o)))
m=g}l=n>=4096
if(l&&k>=4096)continue
if(l){o=e.$1(o+(m-o)*((4096-n)/(k-n)))
n=g}else if(k>=4096){m=e.$1(o+(m-o)*((4096-n)/(k-n)))
k=g}j=f.a
l=!0
if(j!=null){i=j.length
h=i-2
if(!(h>=0))return A.a(j,h)
if(j[h]===o){l=i-1
if(!(l>=0))return A.a(j,l)
l=j[l]!==n}}if(l){s.$0()
l=f.a=A.b([o,n],q)}else l=j
B.c.v(l,A.b([m,k],q))}s.$0()
return d},
rx(a){var s,r,q,p,o,n
for(s=a.length,r=0,q=2;q<s;q+=2){p=a[q]-a[q-2]
o=q+1
if(!(o<s))return A.a(a,o)
n=a[o]-a[q-1]
r+=Math.sqrt(p*p+n*n)}return r},
Ba(a,b,c,d,e,f,g){var s,r,q,p=a.length
if(0>=p)return A.a(a,0)
s=a[0]
r=!0
if(s!==0)if(s!==4096){if(1>=p)return A.a(a,1)
p=a[1]
p=p===0||p===4096
r=p}p=b/4
if(b-c<p)b=c+p
q=A.rA(a,r?B.b.N(b/2*g,b):B.b.N((c/2+d)*g,b),b,c,e,f)
if(q.length===0&&!r)return A.rA(a,A.rx(a)/2,b,c,e,f)
return q},
rA(a4,a5,a6,a7,a8,a9){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=a7/2,a=A.rx(a4),a0=A.b([],t.eL),a1=isFinite(a6),a2=a1?a5-a6:a5,a3=a1?a6:0
a1=!a1
s=a8!==0
r=a4.length
q=0
p=!1
o=2
for(;;){if(!(o<r&&!p))break
n=o-2
if(!(n<r))return A.a(a4,n)
m=a4[n]
n=o-1
if(!(n<r))return A.a(a4,n)
l=a4[n]
if(!(o<r))return A.a(a4,o)
k=a4[o]
n=o+1
if(!(n<r))return A.a(a4,n)
j=k-m
n=a4[n]-l
i=Math.sqrt(j*j+n*n)
for(h=q+i;g=a2+a3,g<h;a2=g){f=(g-q)/i
e=B.b.P(m+j*f)
d=B.b.P(l+n*f)
c=!1
if(e>=0)if(e<4096)if(d>=0)if(d<4096)if(g-b>=0)if(g+b<=a)c=!s||A.yW(a4,B.a.u(o,2)-1,e,d,a7,a8,a9)
if(c)a0.push(new A.Q(e,d,Math.atan2(n,j)))
if(a1){a2=g
p=!0
break}}o+=2
q=h}return a0},
yW(a,a0,a1,a2,a3,a4,a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b
if(a3===0)return!0
s=new A.nP(a)
r=new A.nQ(a)
q=new A.nO()
p=a0+1
for(o=-a3/2,n=a2,m=a1,l=0;l>o;){--p
if(p<0)return!1
k=q.$4(s.$1(p),r.$1(p),m,n)
if(typeof k!=="number")return A.ae(k)
l-=k
m=s.$1(p)
n=r.$1(p)}j=p+1
o=q.$4(s.$1(p),r.$1(p),s.$1(j),r.$1(j))
if(typeof o!=="number")return A.ae(o)
l+=o
i=A.b([],t.I)
h=a.length/2|0
for(o=a3/2,p=j,g=0;l<o;p=j){j=p+1
if(j>=h)return!1
k=r.$1(p)
f=p-1
e=r.$1(f)
if(typeof k!=="number")return k.b0()
if(typeof e!=="number")return A.ae(e)
d=s.$1(p)
f=s.$1(f)
if(typeof d!=="number")return d.b0()
if(typeof f!=="number")return A.ae(f)
c=Math.atan2(k-e,d-f)
f=r.$1(j)
d=r.$1(p)
if(typeof f!=="number")return f.b0()
if(typeof d!=="number")return A.ae(d)
e=s.$1(j)
k=s.$1(p)
if(typeof e!=="number")return e.b0()
if(typeof k!=="number")return A.ae(k)
b=Math.abs(B.b.N(c-Math.atan2(f-d,e-k)+9.42477796076938,6.283185307179586)-3.141592653589793)
i.push(new A.f(l,b))
g+=b
while(l-B.c.gq(i).a>a4)g-=B.c.cs(i,0).b
if(g>a5)return!1
k=q.$4(s.$1(p),r.$1(p),s.$1(j),r.$1(j))
if(typeof k!=="number")return A.ae(k)
l+=k}return!0},
rI(a,b,a0,a1,a2,a3,a4,a5,a6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=a6?0.6*a0:0
for(s=a.length,r=2*a0,q=t.Y,p=0;p<a.length;a.length===s||(0,A.i)(a),++p){o=a[p]
n=b?A.b([o],q):A.Aq(o)
m=n.length
l=0
for(;l<n.length;n.length===m||(0,A.i)(n),++l){k=n[l]
j=b?A.rA(k,A.rx(k)/2,1/0,a1,c,a2):A.Ba(k,a5,a1,r,c,a2,a3)
for(i=j.length,h=0;h<j.length;j.length===i||(0,A.i)(j),++h){g=j[h]
f=g.a
e=g.b
if(b)d=!(f>=0&&f<4096&&e>=0&&e<4096)
else d=!1
if(d)continue
a4.$4(f,e,g.c,k)}}}},
vH(a,b,c,d){var s,r,q,p,o,n=b.d/2,m=b.c,l=a.h(0,m)
if(l==null){l=A.b([],t.I)
a.m(0,m,l)}for(m=l.length,s=n*n,r=0;r<m;++r){q=l[r]
p=q.a-c
o=q.b-d
if(p*p+o*o<s)return!0}l.push(new A.f(c,d))
return!1},
cG:function cG(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j},
qr:function qr(){},
oG:function oG(){},
oF:function oF(a,b){this.a=a
this.b=b},
nP:function nP(a){this.a=a},
nQ:function nQ(a){this.a=a},
nO:function nO(){},
AB(a){var s,r,q,p,o,n,m,l,k=A.b([],t.U),j=new A.kC(a)
try{for(o=a.length;j.b<o;){s=j.B()
n=j.b
m=s
if(typeof m!=="number")return A.ae(m)
r=n+m
n=r
if(typeof n!=="number")return n.h8()
if(n>o)throw A.h(B.bI)
q=j.B()
if(J.j(q,1)||J.j(q,2)){p=A.zS(j)
if(p!=null)J.fi(k,p)}j.b=r}}catch(l){if(t.b0.b(A.aq(l)))throw A.h(B.bA)
else throw l}return k},
um(a,b){var s,r,q,p,o=a.B()
if(o>=10)s=a.b_()
else if(b)throw A.h(A.bH("MLT field type "+o,null,null))
else s=o<4?"id":"geometry"
r=A.b([],t.c8)
if(o===30||o===31)for(q=a.B(),p=0;p<q;++p)r.push(A.um(a,!0))
return new A.hM(o,s,r)},
zS(a4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=null,a1=a4.b_(),a2=a4.B(),a3=A.b([],t.c8)
for(s=a4.B(),r=0;r<s;++r)a3.push(A.um(a4,!1))
q=A.b([],t.s)
p=A.b([],t.D)
for(o=a3.length,n=t.aV,m=a0,l=m,k=0,j=0;j<a3.length;a3.length===o||(0,A.i)(a3),++j){i=a3[j]
h=i.a
if(h<4){g=(h&1)===1?A.fc(a4,A.aD(a4)):a0
f=A.aD(a4)
k=g==null?a0:g.length
if(k==null){e=f.w
e===$&&A.e()
k=e}l=J.bd(A.os(A.is((h&2)!==0?A.iw(a4,f,!1):A.aM(a4,f,!1),k,g),g),n)}else if(h===4){m=A.xo(a4,a4.B(),k)
if(k===0)k=m.a.length}else{e=h>=10
if(e&&h<30){d=B.a.L(h-10,1)
c=d===9?a4.B():1
if(c===0)continue
b=e&&h<30
g=(b?(h&1)===1:h===31)?A.fc(a4,A.aD(a4)):a0
q.push(i.b)
e=e&&h<30
p.push(A.zZ(a4,d,(e?(h&1)===1:h===31)?c-1:c,g,k))}else if(h===30){if(a4.B()===0)continue
for(h=A.A0(a4,i),e=h.length,a=0;a<h.length;h.length===e||(0,A.i)(h),++a){d=h[a]
q.push(d.a)
p.push(d.b)}}else if(h===31){c=a4.B()
if(c===0)continue
for(h=A.zI(a4,i,c),e=h.length,a=0;a<h.length;h.length===e||(0,A.i)(h),++a){d=h[a]
q.push(d.a)
p.push(d.b)}}else break}}if(m==null)return a0
a3=new A.i3(a1,a2,l,q,p,m)
a3.hn(a1,a2,l,q,p,m)
return a3},
zZ(a,b,c,d,e){var s,r,q,p,o,n,m,l,k
if(b===9)return A.va(a,c,d)
s=A.aD(a)
r=a.b
A:{if(0===b){q=[]
for(p=A.fc(a,s),o=p.length,n=0;n<o;++n)q.push(p[n]===1)
m=q
break A}if(1===b||3===b){m=A.is(A.aM(a,s,!0),e,d)
break A}if(2===b||4===b){m=A.is(A.aM(a,s,!1),e,d)
break A}if(5===b){m=A.is(A.iw(a,s,!0),e,d)
break A}if(6===b){m=A.is(A.iw(a,s,!1),e,d)
break A}if(7===b){q=s.r
q===$&&A.e()
l=A.c8(a.a,r,r+q)
q=[]
k=0
for(;;){p=s.f
p===$&&A.e()
if(!(k<p))break
q.push(l.getFloat32(k*4,!0));++k}m=q
break A}if(8===b){q=s.r
q===$&&A.e()
l=A.c8(a.a,r,r+q)
q=[]
k=0
for(;;){p=s.f
p===$&&A.e()
if(!(k<p))break
q.push(l.getFloat64(k*8,!0));++k}m=q
break A}throw A.h(A.bH("MLT scalar type "+b,null,null))}q=s.r
q===$&&A.e()
a.b=r+q
return A.os(m,d)},
is(a,b,c){var s=c==null?b:B.Q.cn(c,0,new A.o0()),r=a.length
if(r!==1||s<=1)return a
if(0>=r)return A.a(a,0)
return A.aa(s,a[0],!1,t.S)},
os(a,b){var s,r,q,p,o
if(b==null)return a
s=[]
for(r=b.length,q=0,p=0;p<r;++p)if(b[p]===1&&q<a.length){o=q+1
if(!(q<a.length))return A.a(a,q)
s.push(a[q])
q=o}else s.push(null)
return s},
va(a,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=null
for(s=a.a,r=a1,q=b,p=q,o=p,n=o,m=n,l=m,k=l,j=0;j<a0;++j){i=A.aD(a)
h=i.a
h===$&&A.e()
switch(h){case 0:g=A.fc(a,i)
if(r==null)r=g
break
case 2:k=A.aM(a,i,!1)
break
case 3:f=A.v2(A.aM(a,i,!1))
h=i.b
h===$&&A.e()
switch(h){case 6:l=f
break
case 5:m=f
break
default:n=f}break
case 1:h=a.b
e=i.r
e===$&&A.e()
d=A.ck(s,h,h+e)
a.b+=e
A:{h=i.b
h===$&&A.e()
if(5===h){p=d
break A}if(1===h||2===h){o=d
break A}if(0===h)q=d}break
default:h=a.b
e=i.r
e===$&&A.e()
a.b=h+e}}if(p!=null&&o!=null){m.toString
o=A.uU(p,m,o)}if(o!=null){l.toString
s=A.rG(o,l)
k.toString
return A.rz(s,k,r)}if(q==null||n==null)return B.a8
c=A.rG(q,n)
if(k!=null)return A.rz(c,k,r)
return A.os(c,r)},
rz(a,b,c){var s,r,q,p,o=[]
for(s=b.length,r=0;r<s;++r){q=b[r]
p=a.length
if(q<p){if(!(q>=0))return A.a(a,q)
p=a[q]}else p=null
o.push(p)}return A.os(o,c)},
rG(a,b){var s,r,q,p,o,n=A.b([],t.s)
for(s=b.length,r=a.length,q=0;p=q+1,p<s;q=p){if(!(q<s))return A.a(b,q)
o=A.ck(a,Math.min(b[q],r),Math.min(b[p],r))
n.push(new A.f2(!0).cO(o,0,null,!0))}return n},
v2(a){var s,r,q=a.length,p=new Uint32Array(q+1)
for(s=0;s<q;s=r){r=s+1
p[r]=p[s]+a[s]}return p},
A0(a,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=null
for(s=a.a,r=b,q=r,p=q,o=p;q==null;){n=A.aD(a)
m=n.a
m===$&&A.e()
if(m===3){l=A.v2(A.aM(a,n,!1))
m=n.b
m===$&&A.e()
if(m===6)o=l
else p=l}else{k=a.b
j=n.r
j===$&&A.e()
i=A.ck(s,k,k+j)
a.b+=j
if(m===1){m=n.b
m===$&&A.e()
m=m===1||m===2}else m=!1
if(m)q=i
else r=i}}if(r!=null){p.toString
q=A.uU(r,p,q)}o.toString
h=A.rG(q,o)
g=A.b([],t.mH)
for(s=a0.c,m=s.length,k=a0.b,f=0;f<s.length;s.length===m||(0,A.i)(s),++f){e=s[f]
if(a.B()===0)continue
j=e.a
if(j>=4)d=j>=10&&j<30
else d=!0
c=(d?(j&1)===1:j===31)?A.fc(a,A.aD(a)):b
g.push(new A.f(k+e.b,A.rz(h,A.aM(a,A.aD(a),!1),c)))}return g},
zI(a9,b0,b1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6=null,a7=b0.c,a8=t.s
if(a7.length===0)s=A.b([b0.b],a8)
else{a8=A.b([],a8)
for(r=a7.length,q=b0.b,p=0;p<a7.length;a7.length===r||(0,A.i)(a7),++p)a8.push(q+a7[p].b)
s=a8}a7=a9.a
a8=a9.b++
r=a7.length
if(!(a8<r))return A.a(a7,a8)
o=a7[a8]
n=A.aM(a9,A.aD(a9),!1)
m=b1-1
l=[]
if((o&1)!==0){a8=a9.b++
if(!(a8<r))return A.a(a7,a8)
k=a7[a8]
B.c.v(l,A.va(a9,k,a6))
m-=k}if((o&2)!==0){B.c.v(l,A.aM(a9,A.aD(a9),!0));--m}else if((o&8)!==0){B.c.v(l,A.iw(a9,A.aD(a9),!0));--m}if((o&4)!==0){B.c.v(l,A.aM(a9,A.aD(a9),!1));--m}else if((o&16)!==0){B.c.v(l,A.iw(a9,A.aD(a9),!1));--m}for(a8=[B.e4,B.eh],r=a8.length,p=0;p<r;++p){q=a8[p]
if((o&q.a)===0)continue
j=A.aD(a9)
i=a9.b
h=j.r
h===$&&A.e()
g=A.c8(a7,i,i+h)
q=q.b===4
f=0
for(;;){i=j.f
i===$&&A.e()
if(!(f<i))break
l.push(q?g.getFloat32(f*4,!0):g.getFloat64(f*8,!0));++f}a9.b+=h;--m}if((o&128)!==0){e=A.fc(a9,A.aD(a9));--m}else e=a6
d=m>0?A.aM(a9,A.aD(a9),!1):B.P
a7=e==null
a8=a7?a6:e.length
if(a8==null)a8=n.length
c=B.a.O(a8,s.length)
b=A.b([],t.mH)
for(a8=n.length,r=t.X,a7=!a7,a=0,a0=0,a1=0;a1<s.length;++a1){a2=A.aa(c,a6,!1,r)
for(q=a1*c,a3=0;a3<c;++a3){if(a7){i=q+a3
if(!(i<e.length))return A.a(e,i)
i=e[i]===0}else i=!1
if(i)continue
a4=a+1
if(!(a>=0&&a<a8))return A.a(n,a)
a5=a0+n[a]
i=d.length
if(a5>i)throw A.h(B.bK)
if(a5-a0!==1){if(!(a0>=0&&a0<i))return A.a(d,a0)
i=d[a0]===3}else i=!0
a2[a3]=i?new A.i4(d,l).dI(a0,a5).a:new A.i4(d,l).fC(a0,a5)
a0=a5
a=a4}if(!(a1<s.length))return A.a(s,a1)
b.push(new A.f(s[a1],a2))}return b},
uU(a,b,c){var s,r,q,p,o,n,m,l,k,j=c.length,i=j*8,h=new Uint8Array(i)
for(s=b.length,r=a.length,q=0,p=0;p<j;++p){o=c[p]
if(o===255){++p
if(p<j){n=q+1
m=c[p]
if(!(q>=0&&q<i))return A.a(h,q)
h[q]=m
q=n}}else{m=o+1
if(m<s){if(!(o<s))return A.a(b,o)
l=b[o]
for(;l<b[m];++l,q=n){n=q+1
if(!(l>=0&&l<r))return A.a(a,l)
k=a[l]
if(!(q>=0&&q<i))return A.a(h,q)
h[q]=k}}}}return A.ck(h,0,q)},
hM:function hM(a,b,c){this.a=a
this.b=b
this.c=c},
o0:function o0(){},
i4:function i4(a,b){this.a=a
this.b=b},
i3:function i3(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=$},
i2:function i2(a,b){this.a=a
this.b=b},
xo(a1,a2,a3){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=null,a=A.aM(a1,A.aD(a1),!1),a0=a.length
if(a0===1&&a3>1){s=new Uint32Array(a3)
if(0>=a0)return A.a(a,0)
B.q.a7(s,0,a3,a[0])
a=s}for(a0=a2-1,r=b,q=r,p=q,o=p,n=o,m=n,l=!1,k=0;k<a0;++k){j=A.aD(a1)
i=j.a
i===$&&A.e()
switch(i){case 3:h=A.aM(a1,j,!1)
i=j.b
i===$&&A.e()
switch(i){case 1:m=h
break
case 2:n=h
break
case 3:o=h
break}break
case 2:g=A.aM(a1,j,!1)
i=j.b
i===$&&A.e()
if(i===0)p=g
if(i===1)l=!0
break
case 1:i=j.b
i===$&&A.e()
if(i===4){q=A.aM(a1,j,!1)
r=j}else q=A.aM(a1,j,!0)
break
default:i=a1.b
f=j.r
f===$&&A.e()
a1.b=i+f}}if(l)p=b
e=b
if(m!=null){d=A.rB(a,m,2)
a0=n!=null
if(a0&&o!=null){c=A.rw(a,d,n,!1)
e=A.zD(a,d,c,o)}else c=a0?A.rw(a,d,n,b):b}else{a0=n!=null
if(a0&&o!=null){c=A.rB(a,n,1)
e=A.rw(a,c,o,!0)}else c=a0?A.rB(a,n,0):b
d=b}if(q==null)a0=new Int32Array(0)
else a0=q
return A.yg(a,d,c,e,p,a0,r).jT()},
rB(a,b,c){var s,r,q,p,o,n,m,l=a.length,k=new Uint32Array(l+1)
for(s=b.length,r=0,q=0;q<l;q=p){p=q+1
o=k[q]
if(a[q]>c&&r<s){n=r+1
if(!(r<s))return A.a(b,r)
m=b[r]
r=n}else m=1
k[p]=o+m}return k},
rw(a,b,c,d){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e
if(B.q.gF(b)>16777216)throw A.h(B.bx)
s=B.q.gF(b)+1
r=new Uint32Array(s)
for(q=a.length,p=b.length,o=c.length,n=d==null,m=1,l=0,k=0;k<q;){j=a[k]
if(n)i=j===1||j===4
else{i=!0
if(j!==5){if(j!==2)if(d)h=j===4||j===1
else h=!1
else h=i
i=h}}if(!(k<p))return A.a(b,k)
g=b[k];++k
if(!(k<p))return A.a(b,k)
for(;g<b[k];++g){h=m-1
if(!(h>=0&&h<s))return A.a(r,h)
h=r[h]
if(i&&l<o){f=l+1
if(!(l>=0&&l<o))return A.a(c,l)
e=c[l]
l=f}else e=1
if(!(m>=0&&m<s))return A.a(r,m)
r[m]=h+e;++m}}return r},
zD(a,a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b
if(B.q.gF(a1)>16777216)throw A.h(B.bz)
s=B.q.gF(a1)+1
r=new Uint32Array(s)
for(q=a.length,p=a0.length,o=a1.length,n=a2.length,m=1,l=1,k=0,j=0;j<q;){i=a[j]
if(!(j<p))return A.a(a0,j)
h=a0[j];++j
if(!(j<p))return A.a(a0,j)
g=i!==0
f=i!==3
for(;h<a0[j];++h){if(g&&f){if(!(m>=0&&m<o))return A.a(a1,m)
e=a1[m]
d=m-1
if(!(d>=0))return A.a(a1,d)
c=e-a1[d]
for(;c>0;--c){e=l-1
if(!(e>=0&&e<s))return A.a(r,e)
e=r[e]
if(k<n){b=k+1
if(!(k>=0))return A.a(a2,k)
d=a2[k]
k=b}else d=0
if(!(l>=0&&l<s))return A.a(r,l)
r[l]=e+d;++l}}else{e=l-1
if(!(e>=0&&e<s))return A.a(r,e)
e=r[e]
if(!(l>=0&&l<s))return A.a(r,l)
r[l]=e+1;++l}++m}}return r},
yg(a,b,c,d,e,f,g){var s=t.t,r=A.b([],s)
s=A.b([],s)
return new A.mw(a,b,c,d,e,f,g,J.iC(a,new A.mx()),r,s)},
vc(a,b){var s,r
for(s=0,r=0;r<b;++r)s=(s|B.a.aq(B.a.L(a,2*r)&1,r))>>>0
return s},
kD:function kD(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
mw:function mw(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=0
_.at=_.as=_.Q=1},
mx:function mx(){},
aD(a){var s,r,q,p,o=new A.kE(),n=a.a,m=a.b,l=a.b=m+1,k=n.length
if(!(m<k))return A.a(n,m)
s=n[m]
o.a=s>>>4
o.b=s&15
a.b=l+1
if(!(l<k))return A.a(n,l)
r=n[l]
l=o.c=r>>>5
n=r>>>2&7
o.d=n
m=r&3
o.e=m
q=o.f=a.B()
p=a.B()
o.r=p
o.w=q
if(l===4){o.y=a.B()
o.z=a.B()
n=q}else if((l===3||n===3)&&m!==0){o.x=a.B()
n=a.B()
o.w=n}else n=q
if(q>16777216||n>16777216||p>k-a.b)A.Z(B.bt)
return o},
fc(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=b.f
d===$&&A.e()
s=d+7>>>3
r=new Uint8Array(s)
q=a.b
p=b.r
p===$&&A.e()
o=q+p
q=a.a
p=q.length
n=0
for(;;){if(!(n<s&&a.b<o))break
m=a.b
l=a.b=m+1
if(!(m<p))return A.a(q,m)
k=q[m]
if(k<=127){a.b=l+1
if(!(l<p))return A.a(q,l)
j=q[l]
i=Math.min(n+k+3,s)
B.Q.a7(r,n,i,j)
n=i}else{h=256-k
m=l
for(;;){if(!(h>0&&n<s))break
g=n+1
l=m+1
a.b=l
if(!(m<p))return A.a(q,m)
m=q[m]
if(!(n>=0&&n<s))return A.a(r,n)
r[n]=m;--h
m=l
n=g}}}a.b=o
f=new Uint8Array(d)
for(e=0;e<d;++e){q=e>>>3
if(!(q<s))return A.a(r,q)
f[e]=r[q]>>>(e&7)&1}return f},
aM(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=a.b,d=b.e
d===$&&A.e()
switch(d){case 1:d=b.r
d===$&&A.e()
s=b.f
s===$&&A.e()
r=A.yk(a.a,e,d,s)
break
case 2:d=b.f
d===$&&A.e()
r=new Uint32Array(d)
for(q=0;q<d;++q)r[q]=a.B()
break
default:d=b.r
d===$&&A.e()
p=A.c8(a.a,e,e+d)
d=b.f
d===$&&A.e()
r=new Uint32Array(d)
for(q=0;q<d;++q)r[q]=p.getUint32(q*4,!0)}d=b.r
d===$&&A.e()
a.b=e+d
d=b.w
if(c){d===$&&A.e()
o=new Int32Array(d)}else{d===$&&A.e()
o=new Uint32Array(d)}d=b.c
d===$&&A.e()
switch(d){case 1:d=b.d
d===$&&A.e()
n=d===3?A.o3(r,b):r
d=o.$flags|0
s=n.length
m=o.length
l=0
q=0
for(;;){if(!(q<m&&q<s))break
if(!(q<s))return A.a(n,q)
k=n[q]
j=k>>>1
l+=(k&1)===0?j:-j-1
d&2&&A.q(o)
if(!(q<m))return A.a(o,q)
o[q]=l;++q}break
case 3:i=A.o3(r,b)
d=o.$flags|0
s=i.length
m=o.length
q=0
for(;;){if(!(q<m&&q<s))break
if(c){if(!(q<s))return A.a(i,q)
k=i[q]
j=k>>>1
k=(k&1)===0?j:-j-1}else{if(!(q<s))return A.a(i,q)
k=i[q]}d&2&&A.q(o)
if(!(q<m))return A.a(o,q)
o[q]=k;++q}break
case 4:d=r.length
s=o.$flags|0
m=o.length
l=0
q=0
for(;;){if(!(q<m&&q<d))break
if(!(q<d))return A.a(r,q)
l+=r[q]
s&2&&A.q(o)
if(!(q<m))return A.a(o,q)
o[q]=l;++q}break
case 2:d=o.$flags|0
s=r.length
m=o.length
h=0
g=0
q=0
for(;;){k=q+1
if(!(k<m&&k<s))break
if(!(q<s))return A.a(r,q)
j=r[q]
f=j>>>1
h+=(j&1)===0?f:-f-1
if(!(k<s))return A.a(r,k)
f=r[k]
j=f>>>1
g+=(f&1)===0?j:-j-1
d&2&&A.q(o)
if(!(q<m))return A.a(o,q)
o[q]=h
if(!(k<m))return A.a(o,k)
o[k]=g
q+=2}break
default:d=o.$flags|0
s=r.length
m=o.length
q=0
for(;;){if(!(q<m&&q<s))break
if(c){if(!(q<s))return A.a(r,q)
k=r[q]
j=k>>>1
k=(k&1)===0?j:-j-1}else{if(!(q<s))return A.a(r,q)
k=r[q]}d&2&&A.q(o)
if(!(q<m))return A.a(o,q)
o[q]=k;++q}}return o},
iw(a,b,c){var s,r,q,p,o,n,m,l,k,j=a.b,i=b.e
i===$&&A.e()
s=t.t
if(i===2){i=A.b([],s)
r=0
for(;;){s=b.f
s===$&&A.e()
if(!(r<s))break
i.push(a.B());++r}q=i}else{i=b.r
i===$&&A.e()
p=A.c8(a.a,j,j+i)
s=A.b([],s)
r=0
for(;;){i=b.f
i===$&&A.e()
if(!(r<i))break
i=r*8
s.push(p.getUint32(i+4,!0)*4294967296+p.getUint32(i,!0));++r}q=s}i=b.r
i===$&&A.e()
a.b=j+i
i=b.w
i===$&&A.e()
o=A.aa(i,0,!1,t.S)
s=b.c
s===$&&A.e()
switch(s){case 1:s=b.d
s===$&&A.e()
n=s===3?A.o3(q,b):q
s=n.length
m=0
r=0
for(;;){if(!(r<i&&r<s))break
if(!(r<s))return A.a(n,r)
l=n[r]
m+=(l&1)===0?B.a.u(l,2):-B.a.u(l+1,2)
if(!(r<i))return A.a(o,r)
o[r]=m;++r}break
case 3:k=A.o3(q,b)
s=k.length
r=0
for(;;){if(!(r<i&&r<s))break
if(c){if(!(r<s))return A.a(k,r)
l=k[r]
l=(l&1)===0?B.a.u(l,2):-B.a.u(l+1,2)}else{if(!(r<s))return A.a(k,r)
l=k[r]}if(!(r<i))return A.a(o,r)
o[r]=l;++r}break
default:s=q.length
r=0
for(;;){if(!(r<i&&r<s))break
if(c){if(!(r<s))return A.a(q,r)
l=q[r]
l=(l&1)===0?B.a.u(l,2):-B.a.u(l+1,2)}else{if(!(r<s))return A.a(q,r)
l=q[r]}if(!(r<i))return A.a(o,r)
o[r]=l;++r}}return o},
o3(a,b){var s,r,q,p,o,n,m,l=b.x
if(l==null)l=a.length/2|0
s=b.w
s===$&&A.e()
r=A.aa(s,0,!1,t.S)
q=0
p=0
for(;;){if(!(p<l&&p+l<a.length))break
o=a.length
if(!(p<o))return A.a(a,p)
n=Math.min(q+a[p],s)
m=p+l
if(!(m<o))return A.a(a,m)
B.c.a7(r,q,n,a[m]);++p
q=n}return r},
yk(a0,a1,a2,a3){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=a2>>>2,a=new Uint32Array(b)
for(s=a0.length,r=a1,q=0;q<b;++q,r+=4){if(!(r<s))return A.a(a0,r)
p=a0[r]
o=r+1
if(!(o<s))return A.a(a0,o)
o=a0[o]
n=r+2
if(!(n<s))return A.a(a0,n)
n=a0[n]
m=r+3
if(!(m<s))return A.a(a0,m)
a[q]=(p<<24|o<<16|n<<8|a0[m])>>>0}l=new Uint32Array(a3)
k=0
if(!B.q.gC(a)){if(0>=b)return A.a(a,0)
j=a[0]
if(B.a.N(j,256)!==0||j>a3)throw A.h(B.by)
for(i=1;k<j;){h=Math.min(65536,j-k)
i=A.yj(a,l,i,k,h)
k+=h}}else i=0
g=0
f=0
e=0
for(;;){if(!(k<a3&&i<b))break
if(!(i>=0&&i<b))return A.a(a,i)
d=B.a.dc(a[i],e)&255
e+=8
if(e===32){++i
e=0}g=(g|B.a.aq(d&127,f))>>>0
if((d&128)!==0){c=k+1
if(!(k<a3))return A.a(l,k)
l[k]=g
k=c
g=0
f=0}else f+=7}return l},
yj(b0,b1,b2,b3,b4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9=b0.length
if(!(b2>=0&&b2<a9))return A.a(b0,b2)
s=b2+b0[b2]
if(!(s<a9))return A.a(b0,s)
r=b0[s]
q=s+1
p=new Uint8Array(r)
for(o=0;o<r;++o){n=q+(o>>>2)
if(!(n<a9))return A.a(b0,n)
p[o]=B.a.dc(b0[n],(o&3)*8)&255}m=q+(r+3>>>2)
l=m+1
if(!(m<a9))return A.a(b0,m)
k=b0[m]
j=A.aa(33,null,!1,t.lf)
i=A.aa(33,0,!1,t.S)
for(m=l,h=2;h<=32;++h){if((B.a.hd(k,h-1)&1)===0)continue
l=m+1
if(!(m>=0&&m<a9))return A.a(b0,m)
g=b0[m]
f=new Uint32Array((g+31&4294967264)>>>0)
for(m=l,e=0;e<g;e+=32){A.uo(b0,m,f,e,h)
m+=h}m-=B.a.L((e-g)*h,5)
j[h]=f}d=b2+1
for(a9=B.a.u(b4,256),n=b1.length,c=b1.$flags|0,b=0,a=0;a<a9;++a){a0=b+1
if(!(b>=0&&b<r))return A.a(p,b)
h=p[b]
b=a0+1
if(!(a0>=0&&a0<r))return A.a(p,a0)
a1=p[a0]
a2=b3+a*256
if(h===32){B.q.a0(b1,a2,a2+256,b0,d)
d+=256}else if(h>0)for(a3=0;a3<8;++a3){A.uo(b0,d,b1,a2+a3*32,h)
d+=h}if(a1===0)continue
a0=b+1
if(!(b>=0&&b<r))return A.a(p,b)
a4=p[b]-h
if(a4===1)for(b=a0,o=0;o<a1;++o,b=a0){a0=b+1
if(!(b>=0&&b<r))return A.a(p,b)
a5=a2+p[b]
if(!(a5>=0&&a5<n))return A.a(b1,a5)
a6=b1[a5]
a7=B.a.aq(1,h)
c&2&&A.q(b1)
b1[a5]=(a6|a7)>>>0}else{if(!(a4>=0&&a4<33))return A.a(j,a4)
f=j[a4]
if(f==null)throw A.h(B.bB)
for(a5=f.length,b=a0,o=0;o<a1;++o,b=a0){a0=b+1
if(!(b>=0&&b<r))return A.a(p,b)
a6=a2+p[b]
if(!(a6>=0&&a6<n))return A.a(b1,a6)
a7=b1[a6]
a8=i[a4]
i[a4]=a8+1
if(!(a8<a5))return A.a(f,a8)
a8=B.a.aq(f[a8],h)
c&2&&A.q(b1)
b1[a6]=(a7|a8)>>>0}}}return m},
uo(a,b,c,d,e){var s,r,q,p,o,n,m,l,k=e===32?4294967295:B.a.aq(1,e)-1
for(s=c.$flags|0,r=a.length,q=0;q<32;++q){p=q*e
o=b+(p>>>5)
n=p&31
if(!(o>=0&&o<r))return A.a(a,o)
m=a[o]>>>n
if(n+e>32){l=o+1
if(!(l<r))return A.a(a,l)
m|=B.a.a8(a[l],32-n)}l=d+q
s&2&&A.q(c)
if(!(l>=0&&l<c.length))return A.a(c,l)
c[l]=(m&k)>>>0}},
kE:function kE(){var _=this
_.w=_.r=_.f=_.e=_.d=_.c=_.b=_.a=$
_.x=null
_.z=_.y=0},
kC:function kC(a){this.a=a
this.b=0},
xt(a){var s,r,q,p,o=A.u(t.N,t.dl),n=a.length,m=new A.c0(a,0,n)
while(m.b<n){s=m.B()
if(s===26){r=m.ak(0)
q=m.b
p=A.xr(a,q,q+r)
o.m(0,p.b,p)
m.b+=r}else m.V(0,s&7)}return new A.kF(o)},
xq(a,b,c,d,e,f){var s,r,q,p=A.aa(e.length/2|0,B.aF,!1,t.X),o=t.N,n=A.u(o,t.S)
for(o=A.jT(d,0,o),s=J.D(o.a),o=o.b,r=new A.ca(s,o);r.k();){q=r.c
q=q>=0?new A.f(o+q,s.gl()):A.Z(A.ai())
n.m(0,q.b,q.a)}return new A.ee(a,b,c,d,f,e,p,n)},
xr(a,b,c){var s,r,q,p,o,n=A.b([],t.s),m=A.b([],t.t),l=A.b([],t.ef),k=new A.c0(a,b,c)
for(s="",r=4096;k.b<c;){q=k.B()
switch(q){case 10:s=k.b_()
break
case 18:p=k.ak(0)
o=k.b
l.push(A.xp(a,o,o+p))
k.b+=p
break
case 26:n.push(k.b_())
break
case 34:p=k.ak(0)
m.push(k.b)
m.push(k.b+p)
k.b+=p
break
case 40:r=k.B()
break
default:k.V(0,q&7)}}return A.xq(a,s,r,n,m,l)},
xs(a,b,c){var s,r,q,p,o=new A.c0(a,b,c)
for(s=null;o.b<c;){r=o.B()
switch(r){case 10:s=o.b_()
break
case 21:q=o.b
p=A.c8(a,q,q+4).getFloat32(0,!0)
o.b+=4
s=p
break
case 25:q=o.b
p=A.c8(a,q,q+8).getFloat64(0,!0)
o.b+=8
s=p
break
case 32:case 40:s=o.B()
break
case 48:p=o.B()
s=(p&1)===0?B.a.u(p,2):-B.a.u(p+1,2)
break
case 56:s=o.B()!==0
break
default:o.V(0,r&7)}}return s},
xp(a,b,c){var s,r,q,p,o,n,m,l,k=new A.c0(a,b,c)
for(s=0,r=null,q=0,p=0,o=0,n=0;k.b<c;){m=k.B()
switch(m){case 8:r=k.B()
break
case 18:l=k.ak(0)
q=k.b
p=q+l
k.b=p
break
case 24:s=k.B()
break
case 34:l=k.ak(0)
o=k.b
n=o+l
k.b=n
break
default:k.V(0,m&7)}}return new A.ed(a,s,r,q,p,o,n)},
kF:function kF(a){this.a=a},
ee:function ee(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=$},
im:function im(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
ed:function ed(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
e_:function e_(a,b){this.a=a
this.b=0
this.c=b},
c0:function c0(a,b,c){this.a=a
this.b=b
this.c=c},
xH(a){return a.length>=127&&A.aQ(a,0,7)==="PMTiles"&&a[7]===3},
r7(a,b){var s=0,r=A.O(t.C),q
var $async$r7=A.P(function(c,d){if(c===1)return A.K(d,r)
for(;;)switch(s){case 0:if(a==null){q=null
s=1
break}A.f5(new A.bo(b),2166136261)
A.f5(new A.as(new A.bo(b),t.gS.j("as<y.E>")),16777619)
q=null
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$r7,r)},
xI(a,b,c){var s,r,q,p,o,n,m,l,k,j
for(s=0,r=1,q=0;q<a;++q){s+=r
r*=4}p=a===0?0:B.a.a8(1,a-1)
o=c
n=b
for(;p>0;p=p>>>1){m=(n&p)>>>0!==0?1:0
l=(o&p)>>>0!==0?1:0
s+=p*p*((3*m^l)>>>0)
if(l===0){if(m===1){k=p-1
n=k-n
o=k-o}j=o
o=n
n=j}}return s},
xG(a,b){var s,r,q=a.length,p=q-1
for(s=0;s<=p;){r=B.a.L(s+p,1)
if(!(r<q))return A.a(a,r)
if(a[r].a<=b)s=r+1
else p=r-1}if(p<0)q=null
else{if(!(p<q))return A.a(a,p)
q=a[p]}return q},
ek(a,b){var s=0,r=A.O(t.p),q,p
var $async$ek=A.P(function(c,d){if(c===1)return A.K(d,r)
for(;;)switch(s){case 0:if(0===b||1===b){p=a
s=3
break}s=2===b?4:5
break
case 4:s=6
return A.B(A.qg(a),$async$ek)
case 6:p=d
s=3
break
case 5:p=A.Z(B.bH)
case 3:q=p
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$ek,r)},
tX(a){var s,r,q,p,o,n,m,l,k,j,i,h,g={}
g.a=0
s=new A.kS(g,a)
r=s.$0()
if(r<0||r>a.length)throw A.h(B.bE)
q=t.S
p=A.aa(r,0,!1,q)
o=A.aa(r,0,!1,q)
n=A.aa(r,0,!1,q)
for(m=0,l=0;l<r;++l){q=s.$0()
if(typeof q!=="number")return A.ae(q)
m+=q
p[l]=m}for(l=0;l<r;++l)o[l]=s.$0()
for(l=0;l<r;++l)n[l]=s.$0()
k=A.b([],t.a8)
for(j=0,l=0;l<r;++l){i=s.$0()
h=i===0&&l>0?j:i-1
q=n[l]
j=h+q
k.push(new A.eB(p[l],o[l],h,q))}return k},
kR:function kR(a,b,c,d,e){var _=this
_.a=a
_.c=b
_.d=c
_.e=d
_.r=_.f=null
_.w=e},
kU:function kU(a){this.a=a},
kT:function kT(a){this.a=a},
kS:function kS(a,b){this.a=a
this.b=b},
hW:function hW(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
eB:function eB(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
Bu(a){var s,r,q,p=A.b([],t.I)
for(s=A.z2(a),r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)p.push(A.zR(s[q],8))
return p},
z2(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=a.a,e=A.b([],t.ot)
for(s=a.c,r=f.length,q=t.n,p=t.b,o=null,n=null,m=0;m<s.length-1;){l=s[m];++m
k=s[m]
j=A.b([],q)
for(i=l*2,h=k*2;i<h;++i){if(!(i<r))return A.a(f,i)
j.push(f[i])}g=A.A1(j)
if(g===0)continue
if(n==null)n=g<0
if(n===g<0){if(o!=null)e.push(o)
o=A.b([j],p)}else if(o!=null)o.push(j)}if(o!=null)e.push(o)
return e},
A1(a){var s,r,q,p,o,n,m,l,k
for(s=a.length,r=s-2,q=0,p=0;p<s;o=p+2,r=p,p=o){if(!(r>=0&&r<s))return A.a(a,r)
n=a[r]
m=a[p]
l=p+1
if(!(l<s))return A.a(a,l)
l=a[l]
k=r+1
if(!(k<s))return A.a(a,k)
q+=(n-m)*(l+a[k])}return q},
yi(a,b,c,d){var s=A.f4(a,b,d),r=new A.bY(a,b,c,s)
r.e=s+c*1.4142135623730951
return r},
zR(a3,a4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2=J.F(a3,0)
for(s=J.l(a2),r=1/0,q=1/0,p=-1/0,o=-1/0,n=0;n<s.gi(a2);n+=2){r=Math.min(r,s.h(a2,n))
p=Math.max(p,s.h(a2,n))
m=n+1
q=Math.min(q,s.h(a2,m))
o=Math.max(o,s.h(a2,m))}l=Math.min(p-r,o-q)
if(l===0)return new A.f(r,q)
k=l/2
s=A.b([],t.ji)
j=new A.mW(s)
for(m=k*1.4142135623730951,i=r;i<p;i+=l)for(h=i+k,g=q;g<o;g+=l){f=g+k
e=A.f4(h,f,a3)
f=new A.bY(h,f,k,e)
f.e=e+m
j.bD(f)}d=A.z1(a3)
for(c=d;s.length!==0;){b=j.kM()
m=c.d
if(b.d>m||m===0||isNaN(m))c=b
m=b.e
m===$&&A.e()
if(m-c.d<=a4)continue
k=b.c/2
m=b.a
h=m-k
f=b.b
e=f-k
a=A.f4(h,e,a3)
a0=new A.bY(h,e,k,a)
a1=k*1.4142135623730951
a0.e=a+a1
j.bD(a0)
m+=k
a0=A.f4(m,e,a3)
e=new A.bY(m,e,k,a0)
e.e=a0+a1
j.bD(e)
f+=k
e=A.f4(h,f,a3)
h=new A.bY(h,f,k,e)
h.e=e+a1
j.bD(h)
h=A.f4(m,f,a3)
f=new A.bY(m,f,k,h)
f.e=h+a1
j.bD(f)}s=d.d
if(s>0&&c.d-s<=a4)return new A.f(d.a,d.b)
return new A.f(c.a,c.b)},
z1(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=J.F(a,0)
for(s=J.l(g),r=s.gi(g)-2,q=0,p=0,o=0,n=0;n<s.gi(g);m=n+2,r=n,n=m){l=s.h(g,n)
k=s.h(g,n+1)
j=s.h(g,r)
i=s.h(g,r+1)
h=l*i-j*k
p+=(l+j)*h
o+=(k+i)*h
q+=h*3}return A.yi(p/q,o/q,0,a)},
f4(a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a
for(s=J.D(a2),r=!1,q=1/0;s.k();){p=s.gl()
for(o=J.l(p),n=o.gi(p)-2,m=0;m<o.gi(p);l=m+2,n=m,m=l){k=o.h(p,m)
j=o.h(p,m+1)
i=o.h(p,n)
h=o.h(p,n+1)
if(j>a1!==h>a1&&a0<(i-k)*(a1-j)/(h-j)+k)r=!r
g=i-k
f=h-j
if(g!==0||f!==0){e=((a0-k)*g+(a1-j)*f)/(g*g+f*f)
if(e>1){d=h
c=i}else if(e>0){c=k+g*e
d=j+f*e}else{d=j
c=k}}else{d=j
c=k}b=a0-c
a=a1-d
q=Math.min(q,b*b+a*a)}}s=r?1:-1
return s*Math.sqrt(q)},
bY:function bY(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=$},
mW:function mW(a){this.a=a},
y6(a){var s,r,q,p,o,n,m,l,k=new A.lZ(),j=a.h(0,"sources"),i=t.f
if(i.b(j)){s=j.gaD()
s=!s.aa(s,k)}else s=!0
if(s)return a
s=t.N
r=A.r4(a,s,t.X)
q=t.z
s=A.u(s,q)
for(p=j.ga6(),p=p.gn(p);p.k();){o=p.gl()
n=o.a
m=o.b
o=A.r(n)
if(k.$1(m)){i.a(m)
l=A.k8(q,q)
l.v(0,m)
l.m(0,"data",B.f)}else l=m
s.m(0,o,l)}r.m(0,"sources",s)
return r},
rd(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=null,f=J.l(a),e=f.h(a,0)
e.toString
A.af(e)
s=A.dA(f.h(a,1))
r=f.h(a,2)
r.toString
A.af(r)
q=f.h(a,3)
q.toString
p=t.f
o=t.N
q=p.a(q).bA(0,o,o)
n=A.uJ(f.h(a,4))
m=f.h(a,5)
A:{if(t.j.b(m)){l=J.l(m)
k=l.h(m,0)
k.toString
k=p.a(k).bA(0,o,t.X)
p=t.g
j=p.a(l.h(m,1))
j=j==null?g:J.bd(j,o)
i=l.h(m,2)
i.toString
A.a1(i)
h=p.a(l.h(m,3))
h=h==null?g:J.bd(h,t.p)
l=p.a(l.h(m,4))
p=new A.ht(k,j,i,h,l==null?g:J.bd(l,o))
break A}p=g
break A}o=f.h(a,6)
o.toString
A.H(o)
l=f.h(a,7)
f=f.h(a,8)
f.toString
return new A.hG(e,new A.eu(s,n,r,q),p,o,l,A.rn(f))},
rc(a){var s,r,q,p,o,n,m,l,k,j,i,h=J.l(a),g=h.h(a,0)
g.toString
A.H(g)
s=new A.mn(a)
r=new A.mm(a)
q=h.h(a,1)
A:{if("build"===q){p=s.$0()
o=h.h(a,6)
o.toString
A.H(o)
n=p.a
m=p.b
p=p.c
l=h.h(a,5)
l.toString
A.H(l)
h=h.h(a,7)
h.toString
A.H(h)
if(!(h>=0&&h<4))return A.a(B.aV,h)
g=new A.d6(B.aV[h],new A.bh(n,m,p,o),l,g)
h=g
break A}if("find"===q){p=s.$0()
o=r.$1(5)
n=r.$1(6)
m=r.$1(7)
l=r.$1(8)
h=h.h(a,9)==null?null:new A.f(r.$1(9),r.$1(10))
g=new A.fO(p,o,n,m,l,r.$1(11),h,g)
h=g
break A}if("cluster"===q){p=h.h(a,2)
p.toString
p=A.wR(B.cc,A.af(p))
o=h.h(a,3)
o.toString
A.H(o)
n=h.h(a,4)
n.toString
A.H(n)
h=h.h(a,5)
h.toString
g=new A.fl(p,o,n,A.H(h),g)
h=g
break A}if("cancel"===q){h=new A.fv(g)
break A}if("canvas"===q){h=B.b7
break A}if("template"===q){h=h.h(a,2)
h.toString
h=new A.hD(A.af(h),0)
break A}if("fetched"===q){g=h.h(a,2)
g.toString
h=new A.dX(A.af(g),t.C.a(h.h(a,3)),0)
break A}if("states"===q){p=A.b([],t.kb)
h=h.h(a,2)
h.toString
o=t.j
h=J.D(o.a(h))
n=t.f
m=t.N
l=t.X
while(h.k()){k=o.a(h.gl())
j=J.l(k)
i=j.h(k,0)
k=j.h(k,1)
k.toString
p.push(new A.f(i,n.a(k).bA(0,m,l)))}h=new A.hC(p,g)
break A}h=A.Z(A.aG("No worker request is called "+A.r(q),null))}return h},
ht:function ht(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
lZ:function lZ(){},
hG:function hG(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
ml:function ml(){},
mn:function mn(a){this.a=a},
mm:function mm(a){this.a=a},
bU:function bU(a,b){this.a=a
this.b=b},
d6:function d6(a,b,c,d){var _=this
_.b=a
_.c=b
_.d=c
_.a=d},
fv:function fv(a){this.a=a},
fr:function fr(a){this.a=a},
hD:function hD(a,b){this.b=a
this.a=b},
dX:function dX(a,b,c){this.b=a
this.c=b
this.a=c},
hC:function hC(a,b){this.b=a
this.a=b},
fO:function fO(a,b,c,d,e,f,g,h){var _=this
_.b=a
_.c=b
_.d=c
_.e=d
_.f=e
_.r=f
_.w=g
_.a=h},
d9:function d9(a,b){this.a=a
this.b=b},
fl:function fl(a,b,c,d,e){var _=this
_.b=a
_.c=b
_.d=c
_.e=d
_.a=e},
aK:function aK(){},
hs:function hs(a,b){this.b=a
this.a=b},
dO:function dO(a,b){this.b=a
this.a=b},
hv:function hv(a,b,c){this.b=a
this.c=b
this.a=c},
hu:function hu(){},
hp:function hp(a,b){this.c=a
this.a=b},
hq:function hq(a,b,c){this.a=a
this.b=b
this.c=c},
er:function er(a,b){this.c=a
this.a=b},
dW:function dW(a,b){this.b=a
this.a=b},
dL:function dL(a,b){this.b=a
this.a=b},
d8:function d8(a,b){this.b=a
this.a=b},
fy:function fy(a,b,c){this.a=a
this.b=b
this.c=c},
hr:function hr(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
AH(a,b){return B.c.aa(a.ch,new A.q7(a,b))},
Bv(e1,e2,e3,e4,e5,e6,e7,e8,e9){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9,d0,d1,d2,d3,d4,d5,d6=null,d7=e9>0,d8=d7&&A.AH(e2,e3),d9=e4<0||e5<0||e4>=4096||e5>=4096,e0=new A.x(B.f,B.f)
e0.a=e7
s=new Float64Array(4096)
r=t.t
q=A.b([],r)
p=new A.e_(s,q)
o=A.b([],t.aq)
n=new A.qy(e7)
for(s=J.D(e1),m=t.n,l=t.w,k=t.hl,j=k.j("ad<a0.E>"),i=e2.ch,h=e2.ay,g=k.j("a0.E"),f=e2.CW,e=t.s,d=t.k,c=128*e9,b=e2.cx;s.k();){a=s.gl()
a0=A.b([],r)
for(a1=0;a1<i.length;++a1){a2=i[a1].b
if(!(a2>=0&&a2<h.length))return A.a(h,a2)
a2=h[a2]
a3=!1
if(a2.c===e3)if(a2.d===a.gar()){if(!(a1<i.length))return A.a(i,a1)
a2=i[a1]
a2=n.$2(a2.c,a2.d)}else a2=a3
else a2=a3
if(a2)a0.push(a1)}a2=A.b([],r)
for(a1=0;a1<f.length;++a1){a3=f[a1].b
a4=!1
if(a3.b===e3)if(a3.c===a.gar()){if(!(a1<f.length))return A.a(f,a1)
a3=f[a1].b
a3=n.$2(a3.z,a3.Q)}else a3=a4
else a3=a4
if(a3)a2.push(a1)}if(a0.length===0&&a2.length===0)continue
a5=d7&&B.c.aa(a0,new A.qx(e2))
a6=4096/a.gaW()
a7=e4/a6
a8=e5/a6
a9=e6/a6
if(!(e3>=0&&e3<b.length))return A.a(b,e3)
b0=b[e3]
b1=b0 instanceof A.bJ?d6:b0.dz(a.gar())
for(a3=a.gaX(),a4=a3.length,b2=b1!=null,b3=a9+c/a6,b4=0;b4<a3.length;a3.length===a4||(0,A.i)(a3),++b4){b5=a3[b4]
if(d8&&d9&&b5.ga2()!==1)continue
p.b=0
B.c.S(q)
b5.bf(p)
A:{b6=0
if(d.b(e8)){b7=e8.a/a6
b8=e8.b/a6
b8=A.Ab(b5.ga2(),p,a7-b7,a8-b8,a7+b7,a8+b8)
b7=b8
break A}if(e8==null){b7=b5.ga2()
b6=A.yV(b7,p,a7,a8,d8?a.gaW():d6)
b7=b6<=a9
break A}b7=d6}if(!b7)b8=!a5||b5.ga2()===3||b6>b3
else b8=!1
if(b8)continue
b9=b5.aU(a)
if(b2&&b9.h(0,b1)!=null)b9.m(0,"$id",b9.h(0,b1))
e0.b=b9
switch(b5.ga2()){case 1:b8="Point"
break
case 2:b8="LineString"
break
default:b8="Polygon"
break}e0.c=b8
c0=A.b([],e)
c1=b6*a6
for(b8=new A.as(a2,k),b8=new A.ad(b8,b8.gi(0),j),c2=b7,c3=-1;b8.k();c2=!0){b7=b8.d
if(b7==null)b7=g.a(b7)
if(!c2)break
if(b7>>>0!==b7||b7>=f.length)return A.a(f,b7)
if(!f[b7].kd(e0))continue
if(b7>>>0!==b7||b7>=f.length)return A.a(f,b7)
c0.push(f[b7].a)
if(c3<0)c3=i.length+b7}for(b7=new A.as(a0,k),b7=new A.ad(b7,b7.gi(0),j),b8=!c2,c4=c1;b7.k();){c5=b7.d
c6=c5==null?g.a(c5):c5
if(c6>>>0!==c6||c6>=i.length)return A.a(i,c6)
c7=i[c6]
c5=c7.b
if(!(c5>=0&&c5<h.length))return A.a(h,c5)
c8=h[c5]
c9=c8.f
B:{if(B.a1===c9||B.am===c9){c5=b5.ga2()===3
break B}if(B.M===c9){c5=b5.ga2()===1
break B}if(B.F===c9){c5=b5.ga2()!==1
break B}c5=d6}if(!c5||!c8.e.$1(e0))continue
if(d7){d0=c1-A.zi(c7,e0)*e9
if(b8&&d0>e6)continue
c4=Math.min(c4,d0)}c5=c7.a
if(!B.c.t(c0,c5))c0.push(c5)
if(c3<0)c3=c6}if(c0.length===0)continue
b7=Math.max(c4,0)
b8=a.gar()
c5=e0.c
d1=e0.b
d2=A.b([],l)
for(d3=0;d3<q.length-1;){d4=A.b([],m)
if(!(d3<q.length))return A.a(q,d3)
a1=q[d3]*2;++d3
for(;;){if(!(d3<q.length))return A.a(q,d3)
if(!(a1<q[d3]*2))break
d5=p.a
if(!(a1<d5.length))return A.a(d5,a1)
d4.push(d5[a1]*a6);++a1}d2.push(new Float64Array(A.N(d4)))}o.push(new A.hr(c3,b8,c5,c0,d1,d2,b7))}}return o},
zi(a,b){var s,r,q,p,o,n
A:{if(a instanceof A.bF){s=a.cy
r=A.z(a.cx.$1(b))
if(r==null)r=0
if(s==null)q=0
else{q=A.z(s.b.$1(b))
if(q==null)q=0}q=r/2+q
r=q
break A}p=null
r=!1
if(a instanceof A.bN){o=a.cx
p=a.db
r=!a.k3
n=o}else n=null
if(r){r=A.z(n.$1(b))
if(r==null)r=0
if(p==null)q=0
else{q=A.z(p.$1(b))
q=Math.abs(q==null?0:q)}q=r/2+q
r=q
break A}r=0
break A}return r},
yV(a4,a5,a6,a7,a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3=a5.a
if(a4===1){for(s=a5.b,r=a3.length,q=1/0,p=0;p<s;p+=2){if(!(p<r))return A.a(a3,p)
o=a3[p]
n=p+1
if(!(n<r))return A.a(a3,n)
m=a3[n]
if(a8!=null)n=o<0||m<0||o>=a8||m>=a8
else n=!1
if(n)continue
l=o-a6
k=m-a7
q=Math.min(q,l*l+k*k)}return Math.sqrt(q)}for(s=a5.c,r=a3.length,j=a4===3,q=1/0,i=!1,h=0;h<s.length-1;){g=s[h];++h
f=s[h]
if(f-g<2)continue
n=j?f*2-2:g*2
if(!(n>=0&&n<r))return A.a(a3,n)
e=a3[n]
n=j?f*2-1:g*2+1
if(!(n>=0&&n<r))return A.a(a3,n)
d=a3[n]
p=j?g:g+1
for(;p<f;++p,d=b,e=c){n=p*2
if(!(n<r))return A.a(a3,n)
c=a3[n];++n
if(!(n<r))return A.a(a3,n)
b=a3[n]
if(j){if(d>a7!==b>a7&&a6<(c-e)*(a7-d)/(b-d)+e)i=!i}else{l=c-e
k=b-d
a=l*l+k*k
a0=B.b.E(a===0?0:((a6-e)*l+(a7-d)*k)/a,0,1)
a1=e+l*a0-a6
a2=d+k*a0-a7
q=Math.min(q,a1*a1+a2*a2)}}}return i?0:Math.sqrt(q)},
Ab(a,b,c,a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=b.a,d=new A.oB(c,a1,a0,a2)
if(a===1){for(s=e.length,r=0;r<b.b;r+=2){if(!(r<s))return A.a(e,r)
q=e[r]
p=r+1
if(!(p<s))return A.a(e,p)
if(d.$2(q,e[p]))return!0}return!1}o=new A.oz()
n=a===3
for(s=b.c,q=e.length,m=!1,l=0;l<s.length-1;){k=s[l];++l
j=s[l]
if(j-k<2)continue
p=n?j*2-2:k*2
if(!(p>=0&&p<q))return A.a(e,p)
i=e[p]
p=n?j*2-1:k*2+1
if(!(p>=0&&p<q))return A.a(e,p)
h=e[p]
r=n?k:k+1
for(;r<j;++r,h=f,i=g){p=r*2
if(!(p<q))return A.a(e,p)
g=e[p];++p
if(!(p<q))return A.a(e,p)
f=e[p]
if(d.$2(i,h)||d.$2(g,f)||o.$8(i,h,g,f,c,a0,a1,a0)||o.$8(i,h,g,f,a1,a0,a1,a2)||o.$8(i,h,g,f,a1,a2,c,a2)||o.$8(i,h,g,f,c,a2,c,a0))return!0
if(n&&h>a0!==f>a0&&c<(g-i)*(a0-h)/(f-h)+i)m=!m}}return m},
q7:function q7(a,b){this.a=a
this.b=b},
qy:function qy(a){this.a=a},
qx:function qx(a){this.a=a},
oB:function oB(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
oz:function oz(){},
oA:function oA(){},
vJ(a,b,c){var s=B.a.a8(1,b),r=3.141592653589793-6.283185307179586*(c+0.5)/s
return a/(40075016.68557849*Math.cos(Math.atan(0.5*(Math.exp(r)-Math.exp(-r)))))*s*4096},
B5(a,b,c,d){var s
if(a===c)s=a<0||a>4096
else s=!1
if(!s)if(b===d)s=b<0||b>4096
else s=!1
else s=!0
return s},
BA(a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=a0.length,a=b/2|0
if(a1<=0||a<3)return a0
s=t.n
r=A.b([],s)
q=new A.qD(a0,r,a1)
p=(a-1)*2
if(!(p>=0&&p<b))return A.a(a0,p)
o=a0[p];++p
if(!(p<b))return A.a(a0,p)
p=a0[p]
n=a0[0]
if(1>=b)return A.a(a0,1)
m=A.B5(o,p,n,a0[1])
for(l=0;l<a;l=k,m=g){k=l+1
j=k%a
p=l*2
if(!(p<b))return A.a(a0,p)
o=a0[p];++p
if(!(p<b))return A.a(a0,p)
n=a0[p]
i=j*2
if(!(i<b))return A.a(a0,i)
h=a0[i];++i
if(!(i<b))return A.a(a0,i)
i=a0[i]
if(o===h)h=o<0||o>4096
else h=!1
if(!h)if(n===i){n=n<0||n>4096
g=n}else g=!1
else g=!0
if(m||g){r.push(o)
r.push(a0[p])}else q.$3(B.a.N(l-1+a,a),l,j)}f=A.b([],s)
for(l=0;l<r.length;l+=2){e=B.b.P(r[l]*2)/2
b=l+1
if(!(b<r.length))return A.a(r,b)
d=B.b.P(r[b]*2)/2
c=f.length
if(c>0){b=c-2
if(!(b>=0))return A.a(f,b)
b=f[b]===e&&f[c-1]===d}else b=!1
if(b)continue
f.push(e)
f.push(d)}for(;;){b=f.length
if(!(b>2&&f[0]===f[b-2]&&f[1]===f[b-1]))break
B.c.si(f,b-2)}if(b<6)return a0
return new Float64Array(A.N(f))},
BK(a){var s,r,q,p=a.length/2|0,o=new Float64Array(p*4),n=new A.qK(a,o)
for(s=0;s<p;s=q){r=s*4
n.$3(s,B.a.N(s-1+p,p),r)
q=s+1
n.$3(s,q%p,r+2)}return o},
qD:function qD(a,b,c){this.a=a
this.b=b
this.c=c},
qK:function qK(a,b){this.a=a
this.b=b},
tn(a,b,c){var s,r,q,p,o,n,m,l=new A.jh(c,b),k=t.n,j=A.b([],k),i=a.length/2|0
for(s=0;s<i;){r=s*2
q=a.length
if(!(r<q))return A.a(a,r)
p=a[r];++r
if(!(r<q))return A.a(a,r)
o=a[r];++s
r=s%i*2
if(!(r<q))return A.a(a,r)
n=a[r];++r
if(!(r<q))return A.a(a,r)
m=a[r]
if(l.$1(o))B.c.v(j,A.b([p,o],k))
if(!J.j(l.$1(o),l.$1(m)))B.c.v(j,A.b([p+(n-p)*((b-o)/(m-o)),b],k))}return j},
tP(a,b,c,d){var s=c-a,r=d-b,q=Math.sqrt(s*s+r*r)
return new A.f(-r/q,s/q)},
di:function di(a,b){this.a=a
this.b=b},
e8:function e8(a,b){this.a=a
this.b=b},
bi:function bi(a,b){this.a=a
this.b=b},
eb:function eb(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
fx:function fx(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i},
dY:function dY(a,b,c){this.a=a
this.b=b
this.c=c},
jh:function jh(a,b){this.a=a
this.b=b},
e9:function e9(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.f=_.e=_.d=0
_.r=null
_.w=0
_.z=2
_.Q=1.05
_.at=d
_.ay=_.ax=-1},
zM(a,b){var s,r=a.b.as
if(r==null)return 50
s=r.$1(b)
return typeof s=="number"?B.a.E(B.b.M(s),0,4095):50},
lC:function lC(a,b,c,d,e,f,g,h,i,j,k,l,m,n){var _=this
_.a=$
_.b=a
_.c=b
_.d=c
_.e=d
_.f=e
_.r=f
_.w=g
_.x=h
_.y=i
_.z=j
_.Q=k
_.as=l
_.at=m
_.ax=n
_.ay=1},
lL:function lL(a,b){this.a=a
this.b=b},
lN:function lN(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
lM:function lM(a,b,c){this.a=a
this.b=b
this.c=c},
lS:function lS(a,b,c){this.a=a
this.b=b
this.c=c},
lO:function lO(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
lR:function lR(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
lJ:function lJ(a,b){this.a=a
this.b=b},
lK:function lK(a,b){this.a=a
this.b=b},
lU:function lU(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
lT:function lT(a,b,c,d,e,f,g,h,i,j,k){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k},
lP:function lP(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i},
lQ:function lQ(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j},
lH:function lH(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
lI:function lI(){},
lE:function lE(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
lF:function lF(a){this.a=a},
lD:function lD(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
lG:function lG(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
bh:function bh(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
aw:function aw(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
m_:function m_(a,b,c){this.a=a
this.b=b
this.c=c},
m0:function m0(a,b){this.a=a
this.b=b},
d0:function d0(){},
eM:function eM(a,b,c){this.c=a
this.a=b
this.b=c},
eK:function eK(a,b){this.a=a
this.b=b},
eE:function eE(a,b,c,d,e,f,g,h,i,j){var _=this
_.c=a
_.d=b
_.e=c
_.f=d
_.r=e
_.w=f
_.x=g
_.y=h
_.a=i
_.b=j},
BI(a6,a7,a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4=B.a.a8(1,a8.a-a7.a),a5=A.b([],t.U)
for(s=J.D(a6),r=t.n,q=t.t,p=a8.b-a7.b*a4,o=a8.c-a7.c*a4,n=t.q;s.k();){m=s.gl()
l=m.gaW()
k=p*l
j=o*l
i=Math.max(128,B.b.M(128*l/4096))
h=A.b([],n)
g=new Float64Array(4096)
f=A.b([],q)
e=new A.e_(g,f)
for(g=m.gaX(),d=g.length,c=-i,b=l+i,a=0;a<g.length;g.length===d||(0,A.i)(g),++a){a0=g[a]
e.b=0
B.c.S(f)
a0.bf(e)
a1=a0.ga2()
a2=a1===3?A.b([],r):null
a3=A.z5(e,a1,a4,k,j,c,b,a2)
if(a3.length===0)continue
h.push(new A.eU(a1,a0.aU(m),a3,a4,a2))}if(h.length!==0)a5.push(new A.ii(m.gar(),l,h))}return a5},
z5(b2,b3,b4,b5,b6,b7,b8,b9){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1=A.b([],t.b)
if(b3!==1&&b3!==2&&b3!==3)return b1
s=b2.a
for(r=b2.c,q=b3===3,p=t.w,o=s.length,n=0;n<r.length-1;){m={}
l=r[n]*2;++n
k=r[n]*2
if(l===k)continue
m.a=m.b=0
for(j=l,i=1/0,h=1/0,g=-1/0,f=-1/0,e=0,d=0;j<k;j+=2,d=a1,e=a0){if(!(j<o))return A.a(s,j)
c=s[j]
b=j+1
if(!(b<o))return A.a(s,b)
a=s[b]
a0=e+c
m.b=a0
a1=d+a
m.a=a1
if(c<i)i=c
if(c>g)g=c
if(a<h)h=a
if(a>f)f=a}i=i*b4-b5
g=g*b4-b5
h=h*b4-b6
f=f*b4-b6
if(g<b7||i>b8||f<b7||h>b8)continue
a2=i>=b7&&g<=b8&&h>=b7&&f<=b8
a3=q&&!a2
e=k-l
d=e+(a3?2:0)
a4=new Float64Array(d)
for(j=l;j<k;j+=2){b=j-l
if(!(j<o))return A.a(s,j)
a5=s[j]
if(!(b>=0))return A.a(a4,b)
a4[b]=a5*b4-b5
a5=j+1
if(!(a5<o))return A.a(s,a5)
a4[b+1]=s[a5]*b4-b6}a6=!1
if(e>2){if(!(l<o))return A.a(s,l)
b=s[l]
a5=k-2
if(!(a5>=0&&a5<o))return A.a(s,a5)
if(b===s[a5]){b=l+1
if(!(b<o))return A.a(s,b)
b=s[b]
a5=k-1
if(!(a5>=0&&a5<o))return A.a(s,a5)
a5=b===s[a5]
a6=a5}}if(a6){b=m.b
if(!(l<o))return A.a(s,l)
m.b=b-s[l]
b=m.a
a5=l+1
if(!(a5<o))return A.a(s,a5)
m.a=b-s[a5]}b=B.a.u(e,2)
a7=new A.o2(m,b9,b-(a6?1:0),b4,b5,b6)
if(a2){b1.push(a4)
a7.$0()
continue}if(a3){b=a4[0]
if(!(e>=0))return A.a(a4,e)
a4[e]=b
a4[e+1]=a4[1]}a8=A.uM(A.uM(A.b([a4],p),b3,b7,b8,0),b3,b7,b8,1)
for(e=a8.length,a9=0;a9<a8.length;a8.length===e||(0,A.i)(a8),++a9){b0=a8[a9]
b1.push(q?A.aH(b0,0,b0.length-2):b0)
a7.$0()}}return b1},
uM(a2,a3,a4,a5,a6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1=A.b([],t.w)
if(a3===1){for(s=a2.length,r=0;r<a2.length;a2.length===s||(0,A.i)(a2),++r){q=a2[r]
for(p=q.length,o=0;o<p;o+=2){n=o+a6
if(!(n<p))return A.a(q,n)
m=q[n]
if(m>=a4&&m<=a5){n=new Float64Array(2)
n[0]=q[o]
l=o+1
if(!(l<p))return A.a(q,l)
n[1]=q[l]
a1.push(n)}}}return a1}k=a3===3
j=new A.ac(new Float64Array(256))
for(s=a2.length,p=!k,r=0;r<a2.length;a2.length===s||(0,A.i)(a2),++r){i=a2[r]
n=i.length
h=n/2|0
if(h===0)continue
j.b=0
g=new A.nW(i,a6,j)
for(l=h-1,o=0;o<l;++o){f=o*2
e=f+a6
if(!(e<n))return A.a(i,e)
d=i[e]
e=f+2+a6
if(!(e<n))return A.a(i,e)
c=i[e]
if(d<a4){if(c>a4)g.$3(o,o+1,a4)}else if(d>a5){if(c<a5)g.$3(o,o+1,a5)}else{if(!(f<n))return A.a(i,f)
e=i[f];++f
if(!(f<n))return A.a(i,f)
j.a9(e,i[f])}b=c<a4&&d>=a4
if(b)g.$3(o,o+1,a4)
if(c>a5&&d<=a5){g.$3(o,o+1,a5)
b=!0}if(p&&b){f=j.a
a1.push(new Float64Array(f.subarray(0,A.aZ(0,j.b,f.length))))
j.b=0}}l*=2
f=l+a6
if(!(f>=0&&f<n))return A.a(i,f)
a=i[f]
if(a>=a4&&a<=a5){if(!(l>=0&&l<n))return A.a(i,l)
f=i[l];++l
if(!(l<n))return A.a(i,l)
j.a9(f,i[l])}n=!1
if(k){l=j.b
if(l!==0){n=j.a
f=n.length
if(0>=f)return A.a(n,0)
e=n[0]
a0=l-2
if(!(a0>=0&&a0<f))return A.a(n,a0)
if(e===n[a0]){if(1>=f)return A.a(n,1)
e=n[1];--l
if(!(l>=0&&l<f))return A.a(n,l)
l=e!==n[l]
n=l}else n=!0}}if(n){n=j.a
l=n.length
if(0>=l)return A.a(n,0)
f=n[0]
if(1>=l)return A.a(n,1)
j.a9(f,n[1])}n=j.b
if(n!==0){l=j.a
a1.push(new Float64Array(l.subarray(0,A.aZ(0,n,l.length))))}}return a1},
o2:function o2(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
nW:function nW(a,b,c){this.a=a
this.b=b
this.c=c},
ii:function ii(a,b,c){this.a=a
this.b=b
this.c=c},
eU:function eU(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
fe(a,b,c,d,e){return A.By(a,b,c,d,e,e)},
By(a,b,c,d,e,f){var s=0,r=A.O(f),q,p,o,n,m,l,k,j
var $async$fe=A.P(function(g,h){if(g===1)return A.K(h,r)
for(;;)switch(s){case 0:p=e.j("A<0?>"),o=e.j("a_<0?>"),n=0
case 3:if(!(n<2)){s=5
break}j=b
s=6
return A.B(c.$1(B.cr[n]),$async$fe)
case 6:m=j.$1(h)
if(!o.b(m)){l=new A.A($.E,p)
l.a=8
l.c=m
m=l}s=7
return A.B(m,$async$fe)
case 7:k=h
if(k!=null){q=k
s=1
break}s=8
return A.B(a.$0(),$async$fe)
case 8:case 4:++n
s=3
break
case 5:throw A.h(B.bJ)
case 1:return A.L(q,r)}})
return A.M($async$fe,r)},
qz(a){var s=0,r=A.O(t.C)
var $async$qz=A.P(function(b,c){if(b===1)return A.K(c,r)
for(;;)switch(s){case 0:s=2
return A.B(A.Bx(a),$async$qz)
case 2:return A.L(null,r)}})
return A.M($async$qz,r)},
y7(a,b,c,d,e){var s,r,q=2166136261,p=A.f5(new A.bo(a),q),o=b.a,n=b.d,m=new A.eh(o)
A:{s=null
if(o!=null){s=o+"/offline/tiles-"+(A.f5(new A.bo(e),q)+"-"+A.f5(new A.as(new A.bo(e),t.gS.j("as<y.E>")),16777619))
break A}break A}r=B.d.az(a,"pmtiles://")
r=r?new A.kR(B.d.aA(a,10),n,m,!1,A.u(t.S,t.je)):null
return new A.m1(a,c,"tiles-"+p,m,".pbf",n,r,o,s,b.b!=null,d,A.u(t.N,t.p8))},
m1:function m1(a,b,c,d,e,f,g,h,i,j,k,l){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l},
m2:function m2(a,b){this.a=a
this.b=b},
m3:function m3(){},
m4:function m4(a,b,c){this.a=a
this.b=b
this.c=c},
dH(a,b,c){return A.BV(a,b,c)},
BV(b2,b3,b4){var s=0,r=A.O(t.H),q=1,p=[],o=[],n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1
var $async$dH=A.P(function(b5,b6){if(b5===1){p.push(b6)
s=q}for(;;)switch(s){case 0:a9=new A.ih(b3,A.u(t.N,t.j0),A.tq(null,t.H))
b0=A.h4([0,A.ux(a9,A.rd(b2),b3)],t.S,t.ie)
b1=new A.cp(A.bB(b4,"stream",t.K))
q=2
a0=t.W,a1=t.g,a2=t.kR
case 5:s=7
return A.B(b1.k(),$async$dH)
case 7:if(!b6){s=6
break}n=b1.gl()
a3=n
a3.toString
m=a0.a(a3)
l=m
k=null
j=!1
i=null
h=!1
a4={}
a4.a=null
g=null
a3=!1
a5=null
if(J.J(l)===3)if("session"===J.F(l,0)){if(j)a6=k
else{j=!0
a7=J.F(l,1)
k=a7
a6=a7}if(A.b9(a6)){if(j)a5=k
else{j=!0
a7=J.F(l,1)
k=a7
a5=a7}A.H(a5)
a4.a=a5
if(h)a3=i
else{h=!0
a8=J.F(l,2)
i=a8
a3=a8}a3=a1.b(a3)
if(a3){if(h)a6=i
else{h=!0
a8=J.F(l,2)
i=a8
a6=a8}g=a2.a(a6)}}}if(a3){if(g==null){a3=J.wl(b0,a5)
if(a3!=null)a3.aV()}else{f=J.F(b0,a5)
e=null
if(f!=null){e=f
J.fj(e,A.rc(g))}else J.fh(b0,a5,A.ux(a9,A.rd(g),new A.qP(a4,b3)))}s=5
break}A:{d=A.rc(m)
c=null
b=null
a3=d instanceof A.dX
if(a3){c=d.b
b=d.c}if(a3){a3=c
a5=b
a3=a9.c.U(0,a3)
if(a3!=null)a3.aK(a5)
break A}a=null
a=d
a3=J.F(b0,0)
if(a3!=null)a3.an(0,a)}s=5
break
case 6:o.push(4)
s=3
break
case 2:o=[1]
case 3:q=1
s=8
return A.B(b1.ae(),$async$dH)
case 8:s=o.pop()
break
case 4:for(b1=b0,b1=new A.bP(b1,b1.r,b1.e);b1.k();)b1.d.aV()
return A.L(null,r)
case 1:return A.K(p.at(-1),r)}})
return A.M($async$dH,r)},
yo(a,b,c){var s=A.uc(a.a,a.b,a.c).ft(),r=a.d
s=new A.n4(s,r==null?null:A.tu(r,a.e))
s.hm(a,b,c)
return s},
ux(a,b,c){var s=t.S
s=new A.ig(a,b.b,b.d,b.f,c,A.u(s,t.p),new A.b4(new A.A($.E,t.cU),t.ou),A.u(s,t.cP),A.aN(s),A.aN(s))
s.hq(a,b,c)
return s},
v0(a){var s,r=A.b([],t.i9),q=a==null?B.aa:a,p=q.length,o=0
for(;o<q.length;q.length===p||(0,A.i)(q),++o){s=q[o]
r.push(new A.fy(s.a,s.b,s.d))}return r},
qP:function qP(a,b){this.a=a
this.b=b},
ih:function ih(a,b,c){var _=this
_.a=a
_.b=$
_.c=b
_.d=c},
nw:function nw(){},
n4:function n4(a,b){var _=this
_.a=a
_.b=b
_.d=_.c=null},
n5:function n5(){},
ig:function ig(a,b,c,d,e,f,g,h,i,j){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.r=_.f=$
_.w=!1
_.Q=_.z=_.y=_.x=$
_.as=null
_.at=f
_.ax=g
_.ay=null
_.ch=h
_.CW=i
_.cx=j
_.cy=$},
nu:function nu(a){this.a=a},
nv:function nv(a){this.a=a},
nq:function nq(a){this.a=a},
nt:function nt(a){this.a=a},
nj:function nj(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
nk:function nk(){},
nl:function nl(){},
nm:function nm(a,b,c){this.a=a
this.b=b
this.c=c},
np:function np(a,b,c){this.a=a
this.b=b
this.c=c},
no:function no(a,b,c){this.a=a
this.b=b
this.c=c},
nn:function nn(a,b){this.a=a
this.b=b},
nr:function nr(a,b,c){this.a=a
this.b=b
this.c=c},
ns:function ns(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
ac:function ac(a){this.a=a
this.b=0},
fF:function fF(a){this.a=a},
df:function df(a){this.a=a
this.b=0},
hO:function hO(){},
BB(){var s,r={},q=v.G
r.a=r.b=null
r=new A.qF(r,new A.qG(q),q)
if(typeof r=="function")A.Z(A.aG("Attempting to rewrap a JS function.",null))
s=function(a,b){return function(c){return a(b,c,arguments.length)}}(A.yZ,r)
s[$.rX()]=r
q.onmessage=s},
qG:function qG(a){this.a=a},
qF:function qF(a,b,c){this.a=a
this.b=b
this.c=c},
qE:function qE(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
c8(a,b,c){var s=a.BYTES_PER_ELEMENT
c=A.av(b,c,B.a.O(a.byteLength,s))
return J.wb(B.Q.gaJ(a),a.byteOffset+b*s,(c-b)*s)},
ck(a,b,c){var s=a.BYTES_PER_ELEMENT
c=A.av(b,c,B.a.O(a.byteLength,s))
return J.wh(B.Q.gaJ(a),a.byteOffset+b*s,(c-b)*s)},
to(a,b,c){var s=a.BYTES_PER_ELEMENT,r=(A.av(b,c,B.a.O(a.byteLength,s))-b)*s
if(B.a.N(r,4)!==0)throw A.h(A.aG(u.a,null))
return J.wc(B.Z.gaJ(a),a.byteOffset+b*s,B.a.u(r,4))},
aH(a,b,c){var s=a.BYTES_PER_ELEMENT,r=(A.av(b,c,B.a.O(a.byteLength,s))-b)*s
if(B.a.N(r,8)!==0)throw A.h(A.aG("The number of bytes to view must be a multiple of 8",null))
return J.wd(B.n.gaJ(a),a.byteOffset+b*s,B.a.u(r,8))},
vL(a){return v.mangledGlobalNames[a]},
BM(a){return Math.sqrt(a)},
BH(a){return Math.sin(a)},
vl(a){return Math.cos(a)},
BS(a){return Math.tan(a)},
Af(a){return Math.acos(a)},
Ai(a){return Math.asin(a)},
Ap(a){return Math.atan(a)},
Bc(a){return Math.log(a)},
rS(a,b){var s,r,q,p,o,n,m
if(a==null)return b==null
if(b==null||J.J(a.a)!==J.J(b.a))return!1
if(a===b)return!0
for(s=a.a,r=J.l(s),q=a.$ti.y[1],p=b.a,o=J.l(p),n=b.$ti.y[1],m=0;m<r.gi(s);++m)if(!J.j(q.a(r.h(s,m)),n.a(o.h(p,m))))return!1
return!0},
Bg(a,b){var s,r=a.gi(a),q=b.gi(b)
if(r!==q)return!1
if(a===b)return!0
for(r=a.gZ(),r=r.gn(r);r.k();){s=r.gl()
if(!b.H(s)||!J.j(b.h(0,s),a.h(0,s)))return!1}return!0},
qR(a){var s=B.b.E(a,-85.0511,85.0511)*3.141592653589793/180
return(1-Math.log(Math.tan(s)+1/Math.cos(s))/3.141592653589793)/2},
B9(a){var s=3.141592653589793*(1-2*a)
return Math.atan((Math.exp(s)-Math.exp(-s))/2)*180/3.141592653589793},
f5(a,b){var s,r,q,p
for(s=a.gn(a),r=s.$ti.c,q=b;s.k();){p=s.d
q=(q^(p==null?r.a(p):p))>>>0
q=q+(q<<1>>>0)+(q<<4>>>0)+(q<<7>>>0)+(q<<8>>>0)+(q<<24>>>0)>>>0}return B.a.l5(q,36)},
iu(a,b){var s,r,q,p,o
if(a==null?b==null:a===b)return!0
s=t.f
if(s.b(a)&&s.b(b)){if(a.gi(a)!==b.gi(b))return!1
for(s=a.ga6(),s=s.gn(s);s.k();){r=s.gl()
q=r.a
p=r.b
if(!b.H(q)||!A.iu(p,b.h(0,q)))return!1}return!0}s=t.j
if(s.b(a)&&s.b(b)){s=J.l(a)
r=J.l(b)
if(s.gi(a)!==r.gi(b))return!1
for(o=0;o<s.gi(a);++o)if(!A.iu(s.h(a,o),r.h(b,o)))return!1
return!0}return J.j(a,b)},
qL(a,b){return A.BL(a,b)},
BL(b4,b5){var s=0,r=A.O(t.eb),q,p=2,o=[],n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3
var $async$qL=A.P(function(b6,b7){if(b6===1){o.push(b7)
s=p}for(;;)A:switch(s){case 0:b2=A.u(t.N,t.aL)
c=b4.length,b=t.f,a=0
case 3:if(!(a<b4.length)){s=5
break}a0=b4[a]
n=null
n=a0.a
a1=a0.b
a2=B.d.ba(a1,"?")
a0=a2<0
m=a0?a1:B.d.a5(a1,0,a2)
l=a0?"":B.d.aA(a1,a2)
a3=0
case 6:if(!(a3<2)){s=8
break}k=B.c6[a3]
p=10
s=13
return A.B(b5.$1(A.r(m)+A.r(k)+".json"+A.r(l)),$async$qL)
case 13:j=b7
if(j==null){s=7
break}i=b.a(B.p.cm(new A.f2(!1).cO(j,0,null,!0),null))
for(a0=i.ga6(),a0=a0.gn(a0);a0.k();){h=a0.gl()
g=null
f=null
e=h
g=e.a
f=e.b
if(!b.b(f))continue
a4=A.ir(f.h(0,"pixelRatio"))
d=a4==null?1:a4
a5=A.r(n)
a6=A.r(g)
a7=A.ir(f.h(0,"width"))
if(a7==null)a7=0
a8=d
if(typeof a8!=="number"){q=A.ae(a8)
s=1
break A}a9=A.ir(f.h(0,"height"))
if(a9==null)a9=0
b0=d
if(typeof b0!=="number"){q=A.ae(b0)
s=1
break A}J.fh(b2,a5+a6,new A.f(a7/a8,a9/b0))}s=8
break
p=2
s=12
break
case 10:p=9
b3=o.pop()
s=12
break
case 9:s=2
break
case 12:case 7:++a3
s=6
break
case 8:case 4:b4.length===c||(0,A.i)(b4),++a
s=3
break
case 5:q=b2
s=1
break
case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$qL,r)},
qX(a,b){return A.aQ(A.b([a.getUint8(b),a.getUint8(b+1),a.getUint8(b+2),a.getUint8(b+3)],t.t),0,null)},
zp(a){var s,r,q,p
for(s=0,r=86;s<=r;){q=B.a.L(s+r,1)
if(!(q<87))return A.a(B.aQ,q)
p=B.aQ[q]
if(a<p.a)r=q-1
else if(a>p.b)s=q+1
else return!0}return!1},
rR(a,b){var s
if(b===0)return 0
for(s=new A.cM(a);s.k();)if(A.zp(s.d))return 0
return b},
aR(a,b){var s=new A.bR(a,b)
s.Q=A.ba(B.c0,a)!==0
s.as=A.B6(a)
s.at=A.ba(B.a6,a)===1
s.ax=A.zN(a)
return s},
zN(a){var s,r
if(a===6752||a===4038)return 254
if(a===3897)return 127
s=A.ba(B.bZ,a)
r=B.cM.h(0,s)
return r==null?s:r},
rt(a){var s=!0
if(!(a>=65024&&a<=65039))if(!(a>=917760&&a<=917999))s=a>=6155&&a<=6157||a===6159
return s},
Bp(a,b,c){var s,r,q,p,o,n,m,l,k=A.b([],t.c)
for(s=J.S(b),r=!0,q=0;q<b.length;q=o){p=q+1
o=p
for(;;){n=b.length
if(o<n){if(!(o>=0))return A.a(b,o)
m=A.ba(B.a6,b[o])
n=m>=1&&m<=3}else n=!1
if(!n)break;++o}if(o===p){if(!(q>=0&&q<b.length))return A.a(b,q)
A.uQ(a,b[q],!0,k)}else{if(J.iC(s.I(b,q,o),A.Bq()))A.Ae(a,b,q,o,k)
else for(l=q;l<o;++l){if(!(l>=0&&l<b.length))return A.a(b,l)
A.uQ(a,b[l],!1,k)}r=!1}}if(r)return k
A.zV(k,c)
return A.zT(a,k)},
uQ(a,b,c,d){var s,r,q,p=a.a.x
p===$&&A.e()
s=p.ag(b)
if(c&&s!==0){d.push(A.aR(b,s))
return}if(A.uP(a,b,c,d)>0)return
if(s!==0){d.push(A.aR(b,s))
return}if(B.aZ.H(b)){r=p.ag(32)
if(r!==0){p=A.aR(b,r)
p.ay=!0
d.push(p)
return}}if(b===8209){q=p.ag(8208)
if(q!==0){d.push(A.aR(b,q))
return}}d.push(A.aR(b,0))},
uP(a,b,c,d){var s,r,q,p,o,n,m,l=A.AC(b)
if(l==null)return 0
s=l.a
r=l.b
q=r===0
if(q)p=0
else{o=a.a.x
o===$&&A.e()
p=o.ag(r)}if(!q&&p===0)return 0
o=a.a.x
o===$&&A.e()
n=o.ag(s)
if(c&&n!==0){d.push(A.aR(s,n))
if(q)return 1
d.push(A.aR(r,p))
return 2}m=A.uP(a,s,c,d)
if(m>0){if(q)return m
d.push(A.aR(r,p))
return m+1}if(n!==0){d.push(A.aR(s,n))
if(q)return 1
d.push(A.aR(r,p))
return 2}return 0},
Ae(a,b,c,d,e){var s,r,q,p,o,n,m,l
for(s=a.a,r=c;r<d;){q=b.length
if(!(r>=0&&r<q))return A.a(b,r)
p=b[r]
o=r+1
if(o<d){if(!(o<q))return A.a(b,o)
n=A.rt(b[o])}else n=!1
m=s.x
if(n){if(!(o<q))return A.a(b,o)
q=b[o]
m===$&&A.e()
l=m.lc(p,q)
if(l!=null){e.push(A.aR(p,l))
r+=2}else{e.push(A.aR(p,m.ag(p)))
r=o}for(;;){if(r<d){if(!(r<b.length))return A.a(b,r)
q=A.rt(b[r])}else q=!1
if(!q)break
if(!(r<b.length))return A.a(b,r)
q=b[r]
e.push(A.aR(q,m.ag(q)));++r}}else{m===$&&A.e()
e.push(A.aR(p,m.ag(p)))
r=o}}},
zV(a,b){var s,r,q,p
for(s=0;r=a.length,s<r;++s){if(!(s>=0))return A.a(a,s)
if(a[s].ax===0)continue
q=s+1
for(;;){if(!(q<r&&a[q].ax!==0))break;++q}if(q-s<=32){p=B.c.I(a,s,q)
A.A4(p)
B.c.a_(a,s,q,p)
if(b)A.zH(a,s,q)}s=q}},
A4(a){var s,r,q,p,o,n,m
for(s=a.length,r=1;r<s;++r){q=a[r]
p=r-1
o=q.ax
for(;;){if(!(p>=0&&a[p].ax>o))break
n=p+1
if(!(p>=0))return A.a(a,p)
m=a[p]
if(!(n>=0))return A.a(a,n)
a[n]=m;--p}o=p+1
if(!(o>=0))return A.a(a,o)
a[o]=q}},
zH(a,b,c){var s,r,q,p,o,n,m,l,k,j
for(s=b,r=220;r<=230;r+=10){q=a.length
for(;;){if(s<c){if(!(s>=0&&s<q))return A.a(a,s)
p=a[s].ax<r}else p=!1
if(!p)break;++s}if(s===c)break
if(!(s>=0&&s<q))return A.a(a,s)
if(a[s].ax>r)continue
o=s
for(;;){if(o<c){if(!(o<a.length))return A.a(a,o)
q=a[o]
q=q.ax===r&&B.eV.t(0,q.a)}else q=!1
if(!q)break;++o}if(s===o)continue
n=B.c.I(a,s,o)
m=B.c.I(a,b,s)
B.c.a_(a,b,b+n.length,n)
B.c.a_(a,b+n.length,o,m)
l=r===220?22:26
for(k=b;j=b+n.length,k<j;++k){if(!(k>=0&&k<a.length))return A.a(a,k)
a[k].ax=l}s=o
b=j}},
zT(a,b){var s,r,q,p,o,n,m,l
if(b.length===0)return b
s=A.b([B.c.gq(b)],t.c)
for(r=a.a,q=0,p=1;p<b.length;++p){o=b[p]
if(o.as)n=q===s.length-1||B.c.gF(s).ax<o.ax
else n=!1
if(n){if(!(q>=0&&q<s.length))return A.a(s,q)
m=A.At(s[q].a,o.a)
if(m!=null){n=r.x
n===$&&A.e()
l=n.ag(m)
if(l!==0){n=A.aR(m,l)
if(!(q<s.length))return A.a(s,q)
s[q]=n
continue}}}s.push(o)
if(o.ax===0)q=s.length-1}return s},
AL(a,b,c){var s,r,q,p,o,n,m,l=B.aZ.h(0,b)
if(l==null)l=0
if(l>0){s=a.a.c
s===$&&A.e()
return B.b.P(s*l)}if(l===-1)return Math.floor(c/2)
if(l===0)return c
if(l===-2){s=A.b([],t.t)
for(r=48;r<=57;++r)s.push(r)
q=s}else q=B.bY
for(s=q.length,p=a.a,o=0;o<q.length;q.length===s||(0,A.i)(q),++o){b=q[o]
n=p.x
n===$&&A.e()
m=n.ag(b)
if(m!==0)return a.b9(m)}return c},
Be(){return A.BB()}},B={}
var w=[A,J,B]
var $={}
A.r2.prototype={}
J.U.prototype={
G(a,b){return a===b},
gR(a){return A.dp(a)},
p(a){return"Instance of '"+A.hf(a)+"'"},
gW(a){return A.bC(A.rr(this))}}
J.e2.prototype={
p(a){return String(a)},
dM(a,b){return b&&a},
dP(a,b){return b||a},
gR(a){return a?519018:218159},
gW(a){return A.bC(t.y)},
$iY:1,
$iw:1}
J.e3.prototype={
G(a,b){return null==b},
p(a){return"null"},
gR(a){return 0},
$iY:1,
$iab:1}
J.e6.prototype={$ia5:1}
J.cc.prototype={
gR(a){return 0},
gW(a){return B.f9},
p(a){return String(a)}}
J.he.prototype={}
J.bz.prototype={}
J.bM.prototype={
p(a){var s=a[$.vN()]
if(s==null)s=a[$.rX()]
if(s==null)return this.hg(a)
return"JavaScript function for "+J.bk(s)}}
J.cC.prototype={
gR(a){return 0},
p(a){return String(a)}}
J.cD.prototype={
gR(a){return 0},
p(a){return String(a)}}
J.n.prototype={
cj(a,b){return new A.bE(a,A.a2(a).j("@<1>").X(b).j("bE<1,2>"))},
A(a,b){a.$flags&1&&A.q(a,29)
a.push(b)},
cs(a,b){a.$flags&1&&A.q(a,"removeAt",1)
if(b<0||b>=a.length)throw A.h(A.u3(b,null))
return a.splice(b,1)[0]},
fL(a,b,c){var s,r
a.$flags&1&&A.q(a,"insertAll",2)
A.xW(b,0,a.length,"index")
if(!t.O.b(c))c=J.t5(c)
s=J.J(c)
a.length=a.length+s
r=b+s
this.a0(a,r,a.length,a,b)
this.a_(a,b,r,c)},
kU(a,b){a.$flags&1&&A.q(a,16)
this.j9(a,b,!0)},
j9(a,b,c){var s,r,q,p=[],o=a.length
for(s=0;s<o;++s){r=a[s]
if(!b.$1(r))p.push(r)
if(a.length!==o)throw A.h(A.a3(a))}q=p.length
if(q===o)return
this.si(a,q)
for(s=0;s<p.length;++s)a[s]=p[s]},
dJ(a,b){return new A.aY(a,b,A.a2(a).j("aY<1>"))},
v(a,b){var s
a.$flags&1&&A.q(a,"addAll",2)
if(Array.isArray(b)){this.ht(a,b)
return}for(s=J.D(b);s.k();)a.push(s.gl())},
ht(a,b){var s,r=b.length
if(r===0)return
if(a===b)throw A.h(A.a3(a))
for(s=0;s<r;++s)a.push(b[s])},
S(a){a.$flags&1&&A.q(a,"clear","clear")
a.length=0},
Y(a,b){var s,r=a.length
for(s=0;s<r;++s){b.$1(a[s])
if(a.length!==r)throw A.h(A.a3(a))}},
aY(a,b,c){return new A.aT(a,b,A.a2(a).j("@<1>").X(c).j("aT<1,2>"))},
aj(a,b){var s,r,q=a.length,p=A.aa(q,"",!1,t.N)
for(s=0;s<a.length;++s){r=A.r(a[s])
if(!(s<q))return A.a(p,s)
p[s]=r}return p.join(b)},
cp(a){return this.aj(a,"")},
an(a,b){return A.aX(a,0,A.bB(b,"count",t.S),A.a2(a).c)},
V(a,b){return A.aX(a,b,null,A.a2(a).c)},
dw(a,b,c){var s,r,q=a.length
for(s=b,r=0;r<q;++r){s=c.$2(s,a[r])
if(a.length!==q)throw A.h(A.a3(a))}return s},
cn(a,b,c){return this.dw(a,b,c,t.z)},
fH(a,b,c){var s,r,q=a.length
for(s=0;s<q;++s){r=a[s]
if(b.$1(r))return r
if(a.length!==q)throw A.h(A.a3(a))}if(c!=null)return c.$0()
throw A.h(A.ai())},
T(a,b){if(!(b>=0&&b<a.length))return A.a(a,b)
return a[b]},
I(a,b,c){if(b<0||b>a.length)throw A.h(A.ag(b,0,a.length,"start",null))
if(c==null)c=a.length
else if(c<b||c>a.length)throw A.h(A.ag(c,b,a.length,"end",null))
if(b===c)return A.b([],A.a2(a))
return A.b(a.slice(b,c),A.a2(a))},
a3(a,b){return this.I(a,b,null)},
bI(a,b,c){A.av(b,c,a.length)
return A.aX(a,b,c,A.a2(a).c)},
gq(a){if(a.length>0)return a[0]
throw A.h(A.ai())},
gF(a){var s=a.length
if(s>0)return a[s-1]
throw A.h(A.ai())},
a0(a,b,c,d,e){var s,r,q,p,o
a.$flags&2&&A.q(a,5)
A.av(b,c,a.length)
s=c-b
if(s===0)return
A.aj(e,"skipCount")
if(t.j.b(d)){r=d
q=e}else{r=J.ct(d,e).bg(0,!1)
q=0}p=J.l(r)
if(q+s>p.gi(r))throw A.h(A.tE())
if(q<b)for(o=s-1;o>=0;--o)a[b+o]=p.h(r,q+o)
else for(o=0;o<s;++o)a[b+o]=p.h(r,q+o)},
a_(a,b,c,d){return this.a0(a,b,c,d,0)},
a7(a,b,c,d){var s,r
a.$flags&2&&A.q(a,"fillRange")
A.av(b,c,a.length)
s=d==null?A.a2(a).c.a(d):d
for(r=b;r<c;++r)a[r]=s},
kY(a,b,c,d){var s,r,q,p,o,n,m=this
a.$flags&1&&A.q(a,"replaceRange","remove from or add to")
A.av(b,c,a.length)
if(!t.O.b(d))d=J.t5(d)
s=c-b
r=J.J(d)
q=b+r
p=a.length
if(s>=r){o=s-r
n=p-o
m.a_(a,b,q,d)
if(o!==0){m.a0(a,q,n,a,c)
m.si(a,n)}}else{n=p+(r-s)
a.length=n
m.a0(a,q,n,a,c)
m.a_(a,b,q,d)}},
aa(a,b){var s,r=a.length
for(s=0;s<r;++s){if(b.$1(a[s]))return!0
if(a.length!==r)throw A.h(A.a3(a))}return!1},
a4(a,b){var s,r=a.length
for(s=0;s<r;++s){if(!b.$1(a[s]))return!1
if(a.length!==r)throw A.h(A.a3(a))}return!0},
au(a,b){var s,r,q,p,o,n
a.$flags&2&&A.q(a,"sort")
s=a.length
if(s<2)return
if(b==null)b=J.zn()
if(s===2){r=a[0]
q=a[1]
p=b.$2(r,q)
if(typeof p!=="number")return p.h8()
if(p>0){a[0]=q
a[1]=r}return}o=0
if(A.a2(a).c.b(null))for(n=0;n<a.length;++n)if(a[n]===void 0){a[n]=null;++o}a.sort(A.dE(b,2))
if(o>0)this.jc(a,o)},
bj(a){return this.au(a,null)},
jc(a,b){var s,r=a.length
for(;s=r-1,r>0;r=s)if(a[s]===null){a[s]=void 0;--b
if(b===0)break}},
bb(a,b,c){var s,r=a.length
if(c>=r)return-1
if(c<0)c=0
for(s=c;s<r;++s){if(!(s<a.length))return A.a(a,s)
if(J.j(a[s],b))return s}return-1},
ba(a,b){return this.bb(a,b,0)},
t(a,b){var s
for(s=0;s<a.length;++s)if(J.j(a[s],b))return!0
return!1},
gC(a){return a.length===0},
gK(a){return a.length!==0},
p(a){return A.r0(a,"[","]")},
bg(a,b){var s=A.b(a.slice(0),A.a2(a))
return s},
fX(a){return this.bg(a,!0)},
fY(a){return A.xi(a,A.a2(a).c)},
gn(a){return new J.bl(a,a.length,A.a2(a).j("bl<1>"))},
gR(a){return A.dp(a)},
gi(a){return a.length},
si(a,b){a.$flags&1&&A.q(a,"set length","change the length of")
if(b<0)throw A.h(A.ag(b,0,null,"newLength",null))
if(b>a.length)A.a2(a).c.a(null)
a.length=b},
h(a,b){if(!(b>=0&&b<a.length))throw A.h(A.q4(a,b))
return a[b]},
m(a,b,c){a.$flags&2&&A.q(a)
if(!(b>=0&&b<a.length))throw A.h(A.q4(a,b))
a[b]=c},
dK(a,b){return new A.bX(a,b.j("bX<0>"))},
kp(a,b){var s
if(0>=a.length)return-1
for(s=0;s<a.length;++s)if(b.$1(a[s]))return s
return-1},
gW(a){return A.bC(A.a2(a))},
$iaB:1,
$iv:1,
$ik:1,
$ip:1,
kg(a,b){return this.gq(a).$1(b)},
kx(a,b){return this.gF(a).$1(b)}}
J.fZ.prototype={
l9(a){var s,r,q
if(!Array.isArray(a))return null
s=a.$flags|0
if((s&4)!==0)r="const, "
else if((s&2)!==0)r="unmodifiable, "
else r=(s&1)!==0?"fixed, ":""
q="Instance of '"+A.hf(a)+"'"
if(r==="")return q
return q+" ("+r+"length: "+a.length+")"}}
J.jX.prototype={}
J.bl.prototype={
gl(){var s=this.d
return s==null?this.$ti.c.a(s):s},
k(){var s,r=this,q=r.a,p=q.length
if(r.b!==p)throw A.h(A.i(q))
s=r.c
if(s>=p){r.d=null
return!1}r.d=q[s]
r.c=s+1
return!0}}
J.cB.prototype={
a1(a,b){var s
if(a<b)return-1
else if(a>b)return 1
else if(a===b){if(a===0){s=this.gco(b)
if(this.gco(a)===s)return 0
if(this.gco(a))return-1
return 1}return 0}else if(isNaN(a)){if(isNaN(b))return 0
return 1}else return-1},
gco(a){return a===0?1/a<0:a<0},
D(a){var s
if(a>=-2147483648&&a<=2147483647)return a|0
if(isFinite(a)){s=a<0?Math.ceil(a):Math.floor(a)
return s+0}throw A.h(A.ay(""+a+".toInt()"))},
am(a){var s,r
if(a>=0){if(a<=2147483647){s=a|0
return a===s?s:s+1}}else if(a>=-2147483648)return a|0
r=Math.ceil(a)
if(isFinite(r))return r
throw A.h(A.ay(""+a+".ceil()"))},
J(a){var s,r
if(a>=0){if(a<=2147483647)return a|0}else if(a>=-2147483648){s=a|0
return a===s?s:s-1}r=Math.floor(a)
if(isFinite(r))return r
throw A.h(A.ay(""+a+".floor()"))},
M(a){if(a>0){if(a!==1/0)return Math.round(a)}else if(a>-1/0)return 0-Math.round(0-a)
throw A.h(A.ay(""+a+".round()"))},
P(a){if(a<0)return-Math.round(-a)
else return Math.round(a)},
E(a,b,c){if(this.a1(b,c)>0)throw A.h(A.c2(b))
if(this.a1(a,b)<0)return b
if(this.a1(a,c)>0)return c
return a},
l6(a,b){var s
if(b<0||b>20)throw A.h(A.ag(b,0,20,"fractionDigits",null))
s=a.toFixed(b)
if(a===0&&this.gco(a))return"-"+s
return s},
l5(a,b){var s,r,q,p,o
if(b<2||b>36)throw A.h(A.ag(b,2,36,"radix",null))
s=a.toString(b)
r=s.length
q=r-1
if(!(q>=0))return A.a(s,q)
if(s.charCodeAt(q)!==41)return s
p=/^([\da-z]+)(?:\.([\da-z]+))?\(e\+(\d+)\)$/.exec(s)
if(p==null)A.Z(A.ay("Unexpected toString result: "+s))
r=p.length
if(1>=r)return A.a(p,1)
s=p[1]
if(3>=r)return A.a(p,3)
o=+p[3]
r=p[2]
if(r!=null){s+=r
o-=r.length}return s+B.d.ap("0",o)},
p(a){if(a===0&&1/a<0)return"-0.0"
else return""+a},
gR(a){var s,r,q,p,o=a|0
if(a===o)return o&536870911
s=Math.abs(a)
r=Math.log(s)/0.6931471805599453|0
q=Math.pow(2,r)
p=s<1?s/q:q/s
return((p*9007199254740992|0)+(p*3542243181176521|0))*599197+r*1259&536870911},
dO(a){return-a},
N(a,b){var s=a%b
if(s===0)return 0
if(s>0)return s
if(b<0)return s-b
else return s+b},
O(a,b){if((a|0)===a)if(b>=1||b<-1)return a/b|0
return this.f6(a,b)},
u(a,b){return(a|0)===a?a/b|0:this.f6(a,b)},
f6(a,b){var s=a/b
if(s>=-2147483648&&s<=2147483647)return s|0
if(s>0){if(s!==1/0)return Math.floor(s)}else if(s>-1/0)return Math.ceil(s)
throw A.h(A.ay("Result of truncating division is "+A.r(s)+": "+A.r(a)+" ~/ "+b))},
a8(a,b){if(b<0)throw A.h(A.c2(b))
return b>31?0:a<<b>>>0},
aq(a,b){return b>31?0:a<<b>>>0},
bM(a,b){var s
if(b<0)throw A.h(A.c2(b))
if(a>0)s=this.c8(a,b)
else{s=b>31?31:b
s=a>>s>>>0}return s},
L(a,b){var s
if(a>0)s=this.c8(a,b)
else{s=b>31?31:b
s=a>>s>>>0}return s},
da(a,b){if(0>b)throw A.h(A.c2(b))
return this.c8(a,b)},
c8(a,b){return b>31?0:a>>>b},
hd(a,b){if(b<0)throw A.h(A.c2(b))
return this.dc(a,b)},
dc(a,b){if(b>31)return 0
return a>>>b},
gW(a){return A.bC(t.cZ)},
$ic:1,
$ibD:1}
J.dg.prototype={
dO(a){return-a},
gW(a){return A.bC(t.S)},
$iY:1,
$id:1}
J.e4.prototype={
gW(a){return A.bC(t.i)},
$iY:1}
J.cb.prototype={
dn(a,b,c){var s=b.length
if(c>s)throw A.h(A.ag(c,0,s,null,null))
return new A.ik(b,a,c)},
dm(a,b){return this.dn(a,b,0)},
dt(a,b){var s=b.length,r=a.length
if(s>r)return!1
return b===this.aA(a,r-s)},
dS(a,b){var s
if(typeof b=="string")return A.b(a.split(b),t.s)
else{if(b instanceof A.e5){s=b.e
s=!(s==null?b.e=b.hR():s)}else s=!1
if(s)return A.b(a.split(b.b),t.s)
else return this.i0(a,b)}},
i0(a,b){var s,r,q,p,o,n,m=A.b([],t.s)
for(s=J.t_(b,a),s=s.gn(s),r=0,q=1;s.k();){p=s.gl()
o=p.gdT()
n=p.gds()
q=n-o
if(q===0&&r===o)continue
m.push(this.a5(a,r,o))
r=n}if(r<a.length||q>0)m.push(this.aA(a,r))
return m},
az(a,b){var s=b.length
if(s>a.length)return!1
return b===a.substring(0,s)},
a5(a,b,c){return a.substring(b,A.av(b,c,a.length))},
aA(a,b){return this.a5(a,b,null)},
bF(a){var s,r,q,p=a.trim(),o=p.length
if(o===0)return p
if(0>=o)return A.a(p,0)
if(p.charCodeAt(0)===133){s=J.tI(p,1)
if(s===o)return""}else s=0
r=o-1
if(!(r>=0))return A.a(p,r)
q=p.charCodeAt(r)===133?J.tJ(p,r):o
if(s===0&&q===o)return p
return p.substring(s,q)},
l7(a){var s=a.trimStart(),r=s.length
if(r===0)return s
if(0>=r)return A.a(s,0)
if(s.charCodeAt(0)!==133)return s
return s.substring(J.tI(s,1))},
l8(a){var s,r=a.trimEnd(),q=r.length
if(q===0)return r
s=q-1
if(!(s>=0))return A.a(r,s)
if(r.charCodeAt(s)!==133)return r
return r.substring(0,J.tJ(r,s))},
ap(a,b){var s,r
if(0>=b)return""
if(b===1||a.length===0)return a
if(b!==b>>>0)throw A.h(B.bf)
for(s=a,r="";;){if((b&1)===1)r=s+r
b=b>>>1
if(b===0)break
s+=s}return r},
kG(a,b,c){var s=b-a.length
if(s<=0)return a
return this.ap(c,s)+a},
kH(a,b,c){var s=b-a.length
if(s<=0)return a
return a+this.ap(c,s)},
bb(a,b,c){var s
if(c<0||c>a.length)throw A.h(A.ag(c,0,a.length,null,null))
s=a.indexOf(b,c)
return s},
ba(a,b){return this.bb(a,b,0)},
t(a,b){return A.BN(a,b,0)},
a1(a,b){var s
if(a===b)s=0
else s=a<b?-1:1
return s},
p(a){return a},
gR(a){var s,r,q
for(s=a.length,r=0,q=0;q<s;++q){r=r+a.charCodeAt(q)&536870911
r=r+((r&524287)<<10)&536870911
r^=r>>6}r=r+((r&67108863)<<3)&536870911
r^=r>>11
return r+((r&16383)<<15)&536870911},
gW(a){return A.bC(t.N)},
gi(a){return a.length},
$iaB:1,
$iY:1,
$io:1}
A.cm.prototype={
gn(a){return new A.fw(J.D(this.gal()),A.C(this).j("fw<1,2>"))},
gi(a){return J.J(this.gal())},
gC(a){return J.d4(this.gal())},
gK(a){return J.iE(this.gal())},
V(a,b){var s=A.C(this)
return A.d7(J.ct(this.gal(),b),s.c,s.y[1])},
an(a,b){var s=A.C(this)
return A.d7(J.fj(this.gal(),b),s.c,s.y[1])},
T(a,b){return A.C(this).y[1].a(J.dI(this.gal(),b))},
gq(a){return A.C(this).y[1].a(J.iD(this.gal()))},
gF(a){return A.C(this).y[1].a(J.qV(this.gal()))},
t(a,b){return J.t0(this.gal(),b)},
p(a){return J.bk(this.gal())}}
A.fw.prototype={
k(){return this.a.k()},
gl(){return this.$ti.y[1].a(this.a.gl())}}
A.cu.prototype={
gal(){return this.a}}
A.eA.prototype={$iv:1}
A.ey.prototype={
h(a,b){return this.$ti.y[1].a(J.F(this.a,b))},
m(a,b,c){J.fh(this.a,b,this.$ti.c.a(c))},
si(a,b){J.wm(this.a,b)},
A(a,b){J.fi(this.a,this.$ti.c.a(b))},
bI(a,b,c){var s=this.$ti
return A.d7(J.wj(this.a,b,c),s.c,s.y[1])},
a0(a,b,c,d,e){var s=this.$ti
J.wn(this.a,b,c,A.d7(d,s.y[1],s.c),e)},
a_(a,b,c,d){return this.a0(0,b,c,d,0)},
$iv:1,
$ip:1}
A.bE.prototype={
cj(a,b){return new A.bE(this.a,this.$ti.j("@<1>").X(b).j("bE<1,2>"))},
gal(){return this.a}}
A.cv.prototype={
bA(a,b,c){return new A.cv(this.a,this.$ti.j("@<1,2>").X(b).X(c).j("cv<1,2,3,4>"))},
H(a){return this.a.H(a)},
h(a,b){return this.$ti.j("4?").a(this.a.h(0,b))},
m(a,b,c){var s=this.$ti
this.a.m(0,s.c.a(b),s.y[1].a(c))},
Y(a,b){this.a.Y(0,new A.iW(this,b))},
gZ(){var s=this.$ti
return A.d7(this.a.gZ(),s.c,s.y[2])},
gaD(){var s=this.$ti
return A.d7(this.a.gaD(),s.y[1],s.y[3])},
gi(a){var s=this.a
return s.gi(s)},
gC(a){var s=this.a
return s.gC(s)},
gK(a){var s=this.a
return s.gK(s)},
ga6(){return this.a.ga6().aY(0,new A.iV(this),this.$ti.j("ao<3,4>"))}}
A.iW.prototype={
$2(a,b){var s=this.a.$ti
this.b.$2(s.y[2].a(a),s.y[3].a(b))},
$S(){return this.a.$ti.j("~(1,2)")}}
A.iV.prototype={
$1(a){var s=this.a.$ti
return new A.ao(s.y[2].a(a.a),s.y[3].a(a.b),s.j("ao<3,4>"))},
$S(){return this.a.$ti.j("ao<3,4>(ao<1,2>)")}}
A.bu.prototype={
p(a){return"LateInitializationError: "+this.a}}
A.bo.prototype={
gi(a){return this.a.length},
h(a,b){var s=this.a
if(!(b>=0&&b<s.length))return A.a(s,b)
return s.charCodeAt(b)}}
A.qs.prototype={
$0(){return A.tq(null,t.H)},
$S:27}
A.l9.prototype={}
A.v.prototype={}
A.a0.prototype={
gn(a){var s=this
return new A.ad(s,s.gi(s),A.C(s).j("ad<a0.E>"))},
gC(a){return this.gi(this)===0},
gq(a){if(this.gi(this)===0)throw A.h(A.ai())
return this.T(0,0)},
gF(a){var s=this
if(s.gi(s)===0)throw A.h(A.ai())
return s.T(0,s.gi(s)-1)},
t(a,b){var s,r=this,q=r.gi(r)
for(s=0;s<q;++s){if(J.j(r.T(0,s),b))return!0
if(q!==r.gi(r))throw A.h(A.a3(r))}return!1},
aa(a,b){var s,r=this,q=r.gi(r)
for(s=0;s<q;++s){if(b.$1(r.T(0,s)))return!0
if(q!==r.gi(r))throw A.h(A.a3(r))}return!1},
aj(a,b){var s,r,q,p=this,o=p.gi(p)
if(b.length!==0){if(o===0)return""
s=A.r(p.T(0,0))
if(o!==p.gi(p))throw A.h(A.a3(p))
for(r=s,q=1;q<o;++q){r=r+b+A.r(p.T(0,q))
if(o!==p.gi(p))throw A.h(A.a3(p))}return r.charCodeAt(0)==0?r:r}else{for(q=0,r="";q<o;++q){r+=A.r(p.T(0,q))
if(o!==p.gi(p))throw A.h(A.a3(p))}return r.charCodeAt(0)==0?r:r}},
cp(a){return this.aj(0,"")},
aY(a,b,c){return new A.aT(this,b,A.C(this).j("@<a0.E>").X(c).j("aT<1,2>"))},
V(a,b){return A.aX(this,b,null,A.C(this).j("a0.E"))},
an(a,b){return A.aX(this,0,A.bB(b,"count",t.S),A.C(this).j("a0.E"))}}
A.bT.prototype={
dW(a,b,c,d){var s,r=this.b
A.aj(r,"start")
s=this.c
if(s!=null){A.aj(s,"end")
if(r>s)throw A.h(A.ag(r,0,s,"start",null))}},
gi2(){var s=J.J(this.a),r=this.c
if(r==null||r>s)return s
return r},
gjv(){var s=J.J(this.a),r=this.b
if(r>s)return s
return r},
gi(a){var s,r=J.J(this.a),q=this.b
if(q>=r)return 0
s=this.c
if(s==null||s>=r)return r-q
return s-q},
T(a,b){var s=this,r=s.gjv()+b
if(b<0||r>=s.gi2())throw A.h(A.jS(b,s.gi(0),s,"index"))
return J.dI(s.a,r)},
V(a,b){var s,r,q=this
A.aj(b,"count")
s=q.b+b
r=q.c
if(r!=null&&s>=r)return new A.dT(q.$ti.j("dT<1>"))
return A.aX(q.a,s,r,q.$ti.c)},
an(a,b){var s,r,q,p=this
A.aj(b,"count")
s=p.c
r=p.b
q=r+b
if(s==null)return A.aX(p.a,r,q,p.$ti.c)
else{if(s<q)return p
return A.aX(p.a,r,q,p.$ti.c)}},
bg(a,b){var s,r,q,p,o=this,n=o.b,m=o.a,l=J.l(m),k=l.gi(m),j=o.c
if(j!=null&&j<k)k=j
s=k-n
if(s<=0){m=o.$ti.c
return b?J.r1(0,m):J.tG(0,m)}r=A.aa(s,l.T(m,n),b,o.$ti.c)
for(q=1;q<s;++q){p=l.T(m,n+q)
if(!(q<r.length))return A.a(r,q)
r[q]=p
if(l.gi(m)<k)throw A.h(A.a3(o))}return r}}
A.ad.prototype={
gl(){var s=this.d
return s==null?this.$ti.c.a(s):s},
k(){var s,r=this,q=r.a,p=J.l(q),o=p.gi(q)
if(r.b!==o)throw A.h(A.a3(q))
s=r.c
if(s>=o){r.d=null
return!1}r.d=p.T(q,s);++r.c
return!0}}
A.cF.prototype={
gn(a){return new A.h5(J.D(this.a),this.b,A.C(this).j("h5<1,2>"))},
gi(a){return J.J(this.a)},
gC(a){return J.d4(this.a)},
gq(a){return this.b.$1(J.iD(this.a))},
gF(a){return this.b.$1(J.qV(this.a))},
T(a,b){return this.b.$1(J.dI(this.a,b))}}
A.dR.prototype={$iv:1}
A.h5.prototype={
k(){var s=this,r=s.b
if(r.k()){s.a=s.c.$1(r.gl())
return!0}s.a=null
return!1},
gl(){var s=this.a
return s==null?this.$ti.y[1].a(s):s}}
A.aT.prototype={
gi(a){return J.J(this.a)},
T(a,b){return this.b.$1(J.dI(this.a,b))}}
A.aY.prototype={
gn(a){return new A.hF(J.D(this.a),this.b)}}
A.hF.prototype={
k(){var s,r
for(s=this.a,r=this.b;s.k();)if(r.$1(s.gl()))return!0
return!1},
gl(){return this.a.gl()}}
A.cR.prototype={
gn(a){var s=this.a
return new A.hn(s.gn(s),this.b,A.C(this).j("hn<1>"))}}
A.dS.prototype={
gi(a){var s=this.a,r=s.gi(s)
s=this.b
if(r>s)return s
return r},
$iv:1}
A.hn.prototype={
k(){if(--this.b>=0)return this.a.k()
this.b=-1
return!1},
gl(){if(this.b<0){this.$ti.c.a(null)
return null}return this.a.gl()}}
A.bS.prototype={
V(a,b){A.c6(b,"count")
A.aj(b,"count")
return new A.bS(this.a,this.b+b,A.C(this).j("bS<1>"))},
gn(a){var s=this.a
return new A.hk(s.gn(s),this.b)}}
A.dc.prototype={
gi(a){var s=this.a,r=s.gi(s)-this.b
if(r>=0)return r
return 0},
V(a,b){A.c6(b,"count")
A.aj(b,"count")
return new A.dc(this.a,this.b+b,this.$ti)},
$iv:1}
A.hk.prototype={
k(){var s,r
for(s=this.a,r=0;r<this.b;++r)s.k()
this.b=0
return s.k()},
gl(){return this.a.gl()}}
A.dT.prototype={
gn(a){return B.b8},
gC(a){return!0},
gi(a){return 0},
gq(a){throw A.h(A.ai())},
gF(a){throw A.h(A.ai())},
T(a,b){throw A.h(A.ag(b,0,0,"index",null))},
t(a,b){return!1},
aa(a,b){return!1},
V(a,b){A.aj(b,"count")
return this},
an(a,b){A.aj(b,"count")
return this}}
A.fK.prototype={
k(){return!1},
gl(){throw A.h(A.ai())}}
A.bX.prototype={
gn(a){return new A.ds(J.D(this.a),this.$ti.j("ds<1>"))}}
A.ds.prototype={
k(){var s,r
for(s=this.a,r=this.$ti.c;s.k();)if(r.b(s.gl()))return!0
return!1},
gl(){return this.$ti.c.a(this.a.gl())}}
A.bL.prototype={
gi(a){return J.J(this.a)},
gC(a){return J.d4(this.a)},
gK(a){return J.iE(this.a)},
gq(a){return new A.f(this.b,J.iD(this.a))},
T(a,b){return new A.f(b+this.b,J.dI(this.a,b))},
t(a,b){var s,r,q,p=null,o=null,n=!1
if(t.k.b(b)){s=b.a
if(A.b9(s)){A.H(s)
r=b.b
n=s>=this.b
o=r
p=s}}if(n){if(typeof p!=="number")return p.b0()
n=J.ct(this.a,p-this.b)
q=n.gn(n)
return q.k()&&J.j(q.gl(),o)}return!1},
an(a,b){A.c6(b,"count")
A.aj(b,"count")
return new A.bL(J.fj(this.a,b),this.b,A.C(this).j("bL<1>"))},
V(a,b){A.c6(b,"count")
A.aj(b,"count")
return new A.bL(J.ct(this.a,b),b+this.b,A.C(this).j("bL<1>"))},
gn(a){return new A.ca(J.D(this.a),this.b)}}
A.cy.prototype={
gF(a){var s,r=this.a,q=J.l(r),p=q.gi(r)
if(p<=0)throw A.h(A.ai())
s=q.gF(r)
if(p!==q.gi(r))throw A.h(A.a3(this))
return new A.f(p-1+this.b,s)},
t(a,b){var s,r,q,p,o=null,n=null,m=!1
if(t.k.b(b)){s=b.a
if(A.b9(s)){A.H(s)
r=b.b
m=s>=this.b
n=r
o=s}}if(m){if(typeof o!=="number")return o.b0()
q=o-this.b
m=this.a
p=J.l(m)
return q<p.gi(m)&&J.j(p.T(m,q),n)}return!1},
an(a,b){A.c6(b,"count")
A.aj(b,"count")
return new A.cy(J.fj(this.a,b),this.b,this.$ti)},
V(a,b){A.c6(b,"count")
A.aj(b,"count")
return new A.cy(J.ct(this.a,b),this.b+b,this.$ti)},
$iv:1}
A.ca.prototype={
k(){if(++this.c>=0&&this.a.k())return!0
this.c=-2
return!1},
gl(){var s=this.c
return s>=0?new A.f(this.b+s,this.a.gl()):A.Z(A.ai())}}
A.dZ.prototype={
si(a,b){throw A.h(A.ay("Cannot change the length of a fixed-length list"))},
A(a,b){throw A.h(A.ay("Cannot add to a fixed-length list"))}}
A.hB.prototype={
m(a,b,c){throw A.h(A.ay("Cannot modify an unmodifiable list"))},
si(a,b){throw A.h(A.ay("Cannot change the length of an unmodifiable list"))},
A(a,b){throw A.h(A.ay("Cannot add to an unmodifiable list"))},
a0(a,b,c,d,e){throw A.h(A.ay("Cannot modify an unmodifiable list"))},
a_(a,b,c,d){return this.a0(0,b,c,d,0)}}
A.dr.prototype={}
A.as.prototype={
gi(a){return J.J(this.a)},
T(a,b){var s=this.a,r=J.l(s)
return r.T(s,r.gi(s)-1-b)}}
A.ly.prototype={}
A.f3.prototype={}
A.f.prototype={$r:"+(1,2)",$s:1}
A.d_.prototype={$r:"+x,y(1,2)",$s:2}
A.Q.prototype={$r:"+(1,2,3)",$s:3}
A.i9.prototype={$r:"+attribution,maxZoom,template(1,2,3)",$s:4}
A.ia.prototype={$r:"+bytes,cancel,jobs(1,2,3)",$s:5}
A.eO.prototype={$r:"+codes,level,levels(1,2,3)",$s:6}
A.ib.prototype={$r:"+features,required,script(1,2,3)",$s:7}
A.ic.prototype={$r:"+height,x,y(1,2,3)",$s:8}
A.aL.prototype={$r:"+(1,2,3,4)",$s:9}
A.eP.prototype={$r:"+bottom,left,right,top(1,2,3,4)",$s:10}
A.eQ.prototype={$r:"+distance,over,x,y,z(1,2,3,4,5)",$s:11}
A.id.prototype={$r:"+blur,halo,italic,phase,sixteenths,size,weight(1,2,3,4,5,6,7)",$s:12}
A.ie.prototype={$r:"+a,arg1,arg2,b,c,d,flags,glyph(1,2,3,4,5,6,7,8)",$s:13}
A.db.prototype={
bA(a,b,c){var s=A.C(this)
return A.tS(this,s.c,s.y[1],b,c)},
gC(a){return this.gi(this)===0},
gK(a){return this.gi(this)!==0},
p(a){return A.r5(this)},
m(a,b,c){A.wB()},
ga6(){return new A.b7(this.k8(),A.C(this).j("b7<ao<1,2>>"))},
k8(){var s=this
return function(){var r=0,q=1,p=[],o,n,m
return function $async$ga6(a,b,c){if(b===1){p.push(c)
r=q}for(;;)switch(r){case 0:o=s.gZ(),o=o.gn(o),n=A.C(s).j("ao<1,2>")
case 2:if(!o.k()){r=3
break}m=o.gl()
r=4
return a.b=new A.ao(m,s.h(0,m),n),1
case 4:r=2
break
case 3:return 0
case 1:return a.c=p.at(-1),3}}}},
$iX:1}
A.ar.prototype={
gi(a){return this.b.length},
gew(){var s=this.$keys
if(s==null){s=Object.keys(this.a)
this.$keys=s}return s},
H(a){if(typeof a!="string")return!1
if("__proto__"===a)return!1
return this.a.hasOwnProperty(a)},
h(a,b){if(!this.H(b))return null
return this.b[this.a[b]]},
Y(a,b){var s,r,q=this.gew(),p=this.b
for(s=q.length,r=0;r<s;++r)b.$2(q[r],p[r])},
gZ(){return new A.cX(this.gew(),this.$ti.j("cX<1>"))},
gaD(){return new A.cX(this.b,this.$ti.j("cX<2>"))}}
A.cX.prototype={
gi(a){return this.a.length},
gC(a){return 0===this.a.length},
gK(a){return 0!==this.a.length},
gn(a){var s=this.a
return new A.cn(s,s.length,this.$ti.j("cn<1>"))}}
A.cn.prototype={
gl(){var s=this.d
return s==null?this.$ti.c.a(s):s},
k(){var s=this,r=s.c
if(r>=s.b){s.d=null
return!1}s.d=s.a[r]
s.c=r+1
return!0}}
A.bI.prototype={
aF(){var s=this,r=s.$map
if(r==null){r=new A.cE(s.$ti.j("cE<1,2>"))
A.vp(s.a,r)
s.$map=r}return r},
H(a){return this.aF().H(a)},
h(a,b){return this.aF().h(0,b)},
Y(a,b){this.aF().Y(0,b)},
gZ(){var s=this.aF()
return new A.aC(s,A.C(s).j("aC<1>"))},
gaD(){var s=this.aF()
return new A.bf(s,A.C(s).j("bf<2>"))},
gi(a){return this.aF().a}}
A.dM.prototype={
U(a,b){A.wC()}}
A.bp.prototype={
gi(a){return this.b},
gC(a){return this.b===0},
gK(a){return this.b!==0},
gn(a){var s,r=this,q=r.$keys
if(q==null){q=Object.keys(r.a)
r.$keys=q}s=q
return new A.cn(s,s.length,r.$ti.j("cn<1>"))},
t(a,b){if(typeof b!="string")return!1
if("__proto__"===b)return!1
return this.a.hasOwnProperty(b)}}
A.de.prototype={
gi(a){return this.a.length},
gC(a){return this.a.length===0},
gK(a){return this.a.length!==0},
gn(a){var s=this.a
return new A.cn(s,s.length,this.$ti.j("cn<1>"))},
aF(){var s,r,q,p,o=this,n=o.$map
if(n==null){n=new A.cE(o.$ti.j("cE<1,1>"))
for(s=o.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
n.m(0,p,p)}o.$map=n}return n},
t(a,b){return this.aF().H(b)}}
A.el.prototype={}
A.m5.prototype={
aw(a){var s,r,q=this,p=new RegExp(q.a).exec(a)
if(p==null)return null
s=Object.create(null)
r=q.b
if(r!==-1)s.arguments=p[r+1]
r=q.c
if(r!==-1)s.argumentsExpr=p[r+1]
r=q.d
if(r!==-1)s.expr=p[r+1]
r=q.e
if(r!==-1)s.method=p[r+1]
r=q.f
if(r!==-1)s.receiver=p[r+1]
return s}}
A.ei.prototype={
p(a){return"Null check operator used on a null value"}}
A.h_.prototype={
p(a){var s,r=this,q="NoSuchMethodError: method not found: '",p=r.b
if(p==null)return"NoSuchMethodError: "+r.a
s=r.c
if(s==null)return q+p+"' ("+r.a+")"
return q+p+"' on '"+s+"' ("+r.a+")"}}
A.hA.prototype={
p(a){var s=this.a
return s.length===0?"Error":"Error: "+s}}
A.kK.prototype={
p(a){return"Throw of null ('"+(this.a===null?"null":"undefined")+"' from JavaScript)"}}
A.dU.prototype={}
A.eV.prototype={
p(a){var s,r=this.b
if(r!=null)return r
r=this.a
s=r!==null&&typeof r==="object"?r.stack:null
return this.b=s==null?"":s},
$iaP:1}
A.cw.prototype={
p(a){var s=this.constructor,r=s==null?null:s.name
return"Closure '"+A.vM(r==null?"unknown":r)+"'"},
gW(a){var s=A.rL(this)
return A.bC(s==null?A.aJ(this):s)},
glj(){return this},
$C:"$1",
$R:1,
$D:null}
A.iY.prototype={$C:"$0",$R:0}
A.iZ.prototype={$C:"$2",$R:2}
A.lB.prototype={}
A.le.prototype={
p(a){var s=this.$static_name
if(s==null)return"Closure of unknown static method"
return"Closure '"+A.vM(s)+"'"}}
A.dJ.prototype={
G(a,b){if(b==null)return!1
if(this===b)return!0
if(!(b instanceof A.dJ))return!1
return this.$_target===b.$_target&&this.a===b.a},
gR(a){return(A.dG(this.a)^A.dp(this.$_target))>>>0},
p(a){return"Closure '"+this.$_name+"' of "+("Instance of '"+A.hf(this.a)+"'")}}
A.hh.prototype={
p(a){return"RuntimeError: "+this.a}}
A.b2.prototype={
gi(a){return this.a},
gC(a){return this.a===0},
gK(a){return this.a!==0},
gZ(){return new A.aC(this,A.C(this).j("aC<1>"))},
gaD(){return new A.bf(this,A.C(this).j("bf<2>"))},
ga6(){return new A.bO(this,A.C(this).j("bO<1,2>"))},
H(a){var s,r
if(typeof a=="string"){s=this.b
if(s==null)return!1
return s[a]!=null}else if(typeof a=="number"&&(a&0x3fffffff)===a){r=this.c
if(r==null)return!1
return r[a]!=null}else return this.kq(a)},
kq(a){var s=this.d
if(s==null)return!1
return this.bc(this.eo(s,a),a)>=0},
v(a,b){b.Y(0,new A.jY(this))},
h(a,b){var s,r,q,p,o=null
if(typeof b=="string"){s=this.b
if(s==null)return o
r=s[b]
q=r==null?o:r.b
return q}else if(typeof b=="number"&&(b&0x3fffffff)===b){p=this.c
if(p==null)return o
r=p[b]
q=r==null?o:r.b
return q}else return this.kr(b)},
kr(a){var s,r,q=this.d
if(q==null)return null
s=this.eo(q,a)
r=this.bc(s,a)
if(r<0)return null
return s[r].b},
m(a,b,c){var s,r,q=this
if(typeof b=="string"){s=q.b
q.dX(s==null?q.b=q.d2():s,b,c)}else if(typeof b=="number"&&(b&0x3fffffff)===b){r=q.c
q.dX(r==null?q.c=q.d2():r,b,c)}else q.kt(b,c)},
kt(a,b){var s,r,q,p=this,o=p.d
if(o==null)o=p.d=p.d2()
s=p.bC(a)
r=o[s]
if(r==null)o[s]=[p.cF(a,b)]
else{q=p.bc(r,a)
if(q>=0)r[q].b=b
else r.push(p.cF(a,b))}},
be(a,b){var s,r,q=this
if(q.H(a)){s=q.h(0,a)
return s==null?A.C(q).y[1].a(s):s}r=b.$0()
q.m(0,a,r)
return r},
U(a,b){var s=this
if(typeof b=="string")return s.dY(s.b,b)
else if(typeof b=="number"&&(b&0x3fffffff)===b)return s.dY(s.c,b)
else return s.ks(b)},
ks(a){var s,r,q,p,o=this,n=o.d
if(n==null)return null
s=o.bC(a)
r=n[s]
q=o.bc(r,a)
if(q<0)return null
p=r.splice(q,1)[0]
o.dZ(p)
if(r.length===0)delete n[s]
return p.b},
S(a){var s=this
if(s.a>0){s.b=s.c=s.d=s.e=s.f=null
s.a=0
s.cE()}},
Y(a,b){var s=this,r=s.e,q=s.r
while(r!=null){b.$2(r.a,r.b)
if(q!==s.r)throw A.h(A.a3(s))
r=r.c}},
dX(a,b,c){var s=a[b]
if(s==null)a[b]=this.cF(b,c)
else s.b=c},
dY(a,b){var s
if(a==null)return null
s=a[b]
if(s==null)return null
this.dZ(s)
delete a[b]
return s.b},
cE(){this.r=this.r+1&1073741823},
cF(a,b){var s,r=this,q=new A.k7(a,b)
if(r.e==null)r.e=r.f=q
else{s=r.f
s.toString
q.d=s
r.f=s.c=q}++r.a
r.cE()
return q},
dZ(a){var s=this,r=a.d,q=a.c
if(r==null)s.e=q
else r.c=q
if(q==null)s.f=r
else q.d=r;--s.a
s.cE()},
bC(a){return J.W(a)&1073741823},
eo(a,b){return a[this.bC(b)]},
bc(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;++r)if(J.j(a[r].a,b))return r
return-1},
p(a){return A.r5(this)},
d2(){var s=Object.create(null)
s["<non-identifier-key>"]=s
delete s["<non-identifier-key>"]
return s}}
A.jY.prototype={
$2(a,b){this.a.m(0,a,b)},
$S(){return A.C(this.a).j("~(1,2)")}}
A.k7.prototype={}
A.aC.prototype={
gi(a){return this.a.a},
gC(a){return this.a.a===0},
gn(a){var s=this.a
return new A.h3(s,s.r,s.e)},
t(a,b){return this.a.H(b)}}
A.h3.prototype={
gl(){return this.d},
k(){var s,r=this,q=r.a
if(r.b!==q.r)throw A.h(A.a3(q))
s=r.c
if(s==null){r.d=null
return!1}else{r.d=s.a
r.c=s.c
return!0}}}
A.bf.prototype={
gi(a){return this.a.a},
gC(a){return this.a.a===0},
gn(a){var s=this.a
return new A.bP(s,s.r,s.e)}}
A.bP.prototype={
gl(){return this.d},
k(){var s,r=this,q=r.a
if(r.b!==q.r)throw A.h(A.a3(q))
s=r.c
if(s==null){r.d=null
return!1}else{r.d=s.b
r.c=s.c
return!0}}}
A.bO.prototype={
gi(a){return this.a.a},
gC(a){return this.a.a===0},
gn(a){var s=this.a
return new A.h2(s,s.r,s.e,this.$ti.j("h2<1,2>"))}}
A.h2.prototype={
gl(){var s=this.d
s.toString
return s},
k(){var s,r=this,q=r.a
if(r.b!==q.r)throw A.h(A.a3(q))
s=r.c
if(s==null){r.d=null
return!1}else{r.d=new A.ao(s.a,s.b,r.$ti.j("ao<1,2>"))
r.c=s.c
return!0}}}
A.e7.prototype={
bC(a){return A.dG(a)&1073741823},
bc(a,b){var s,r,q
if(a==null)return-1
s=a.length
for(r=0;r<s;++r){q=a[r].a
if(q==null?b==null:q===b)return r}return-1}}
A.cE.prototype={
bC(a){return A.Au(a)&1073741823},
bc(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;++r)if(J.j(a[r].a,b))return r
return-1}}
A.qh.prototype={
$1(a){return this.a(a)},
$S:50}
A.qi.prototype={
$2(a,b){return this.a(a,b)},
$S:85}
A.qj.prototype={
$1(a){return this.a(a)},
$S:49}
A.dy.prototype={
gW(a){return A.bC(this.ep())},
ep(){return A.AJ(this.$r,this.bX())},
p(a){return this.f8(!1)},
f8(a){var s,r,q,p,o,n=this.ib(),m=this.bX(),l=(a?"Record ":"")+"("
for(s=n.length,r="",q=0;q<s;++q,r=", "){l+=r
p=n[q]
if(typeof p=="string")l=l+p+": "
if(!(q<m.length))return A.a(m,q)
o=m[q]
l=a?l+A.u0(o):l+A.r(o)}l+=")"
return l.charCodeAt(0)==0?l:l},
ib(){var s,r=this.$s
while($.eR.length<=r)$.eR.push(null)
s=$.eR[r]
if(s==null){s=this.hQ()
if(!(r<$.eR.length))return A.a($.eR,r)
$.eR[r]=s}return s},
hQ(){var s,r,q,p,o,n=this.$r,m=n.indexOf("("),l=n.substring(1,m),k=n.substring(m),j=k==="()"?0:k.replace(/[^,]/g,"").length+1,i=t.K,h=J.tF(j,i)
for(s=0;s<j;++s)h[s]=s
if(l!==""){r=l.split(",")
s=r.length
for(q=h.length,p=j;s>0;){--p;--s
o=r[s]
if(!(p>=0&&p<q))return A.a(h,p)
h[p]=o}}h=A.xj(h,!1,i)
h.$flags=3
return h}}
A.i6.prototype={
bX(){return[this.a,this.b]},
G(a,b){if(b==null)return!1
return b instanceof A.i6&&this.$s===b.$s&&J.j(this.a,b.a)&&J.j(this.b,b.b)},
gR(a){return A.ej(this.$s,this.a,this.b,B.e,B.e,B.e,B.e)}}
A.i7.prototype={
bX(){return[this.a,this.b,this.c]},
G(a,b){var s=this
if(b==null)return!1
return b instanceof A.i7&&s.$s===b.$s&&J.j(s.a,b.a)&&J.j(s.b,b.b)&&J.j(s.c,b.c)},
gR(a){var s=this
return A.ej(s.$s,s.a,s.b,s.c,B.e,B.e,B.e)}}
A.i8.prototype={
bX(){return this.a},
G(a,b){if(b==null)return!1
return b instanceof A.i8&&this.$s===b.$s&&A.yz(this.a,b.a)},
gR(a){return A.ej(this.$s,A.xB(this.a),B.e,B.e,B.e,B.e,B.e)}}
A.e5.prototype={
p(a){return"RegExp/"+this.a+"/"+this.b.flags},
giK(){var s=this,r=s.c
if(r!=null)return r
r=s.b
return s.c=A.tK(s.a,r.multiline,!r.ignoreCase,r.unicode,r.dotAll,"g")},
hR(){var s,r=this.a
if(!B.d.t(r,"("))return!1
s=this.b.unicode?"u":""
return new RegExp("(?:)|"+r,s).exec("").length>1},
dn(a,b,c){var s=b.length
if(c>s)throw A.h(A.ag(c,0,s,null,null))
return new A.hI(this,b,c)},
dm(a,b){return this.dn(0,b,0)},
i4(a,b){var s,r=this.giK()
r.lastIndex=b
s=r.exec(a)
if(s==null)return null
return new A.i1(s)}}
A.i1.prototype={
gdT(){return this.b.index},
gds(){var s=this.b
return s.index+s[0].length},
$iea:1,
$ihg:1}
A.hI.prototype={
gn(a){return new A.hJ(this.a,this.b,this.c)}}
A.hJ.prototype={
gl(){var s=this.d
return s==null?t.lu.a(s):s},
k(){var s,r,q,p,o,n,m=this,l=m.b
if(l==null)return!1
s=m.c
r=l.length
if(s<=r){q=m.a
p=q.i4(l,s)
if(p!=null){m.d=p
o=p.gds()
if(p.b.index===o){s=!1
if(q.b.unicode){q=m.c
n=q+1
if(n<r){if(!(q>=0&&q<r))return A.a(l,q)
q=l.charCodeAt(q)
if(q>=55296&&q<=56319){if(!(n>=0))return A.a(l,n)
s=l.charCodeAt(n)
s=s>=56320&&s<=57343}}}o=(s?o+1:o)+1}m.c=o
return!0}}m.b=m.d=null
return!1}}
A.eo.prototype={
gds(){return this.a+this.c.length},
$iea:1,
gdT(){return this.a}}
A.ik.prototype={
gn(a){return new A.nB(this.a,this.b,this.c)},
gq(a){var s=this.b,r=this.a.indexOf(s,this.c)
if(r>=0)return new A.eo(r,s)
throw A.h(A.ai())}}
A.nB.prototype={
k(){var s,r,q=this,p=q.c,o=q.b,n=o.length,m=q.a,l=m.length
if(p+n>l){q.d=null
return!1}s=m.indexOf(o,p)
if(s<0){q.c=l+1
q.d=null
return!1}r=s+n
q.d=new A.eo(s,o)
q.c=r===q.c?r+1:r
return!0},
gl(){var s=this.d
s.toString
return s}}
A.mA.prototype={
aH(){var s=this.b
if(s===this)throw A.h(new A.bu("Local '' has not been initialized."))
return s}}
A.mY.prototype={
d7(){var s,r=this,q=r.b
if(q===r){s=r.c.$0()
if(r.b!==r)throw A.h(new A.bu("Local '' has been assigned during initialization."))
r.b=s
q=s}return q}}
A.dl.prototype={
gfM(a){return a.byteLength},
gW(a){return B.f2},
fm(a,b,c){A.b_(a,b,c)
return c==null?new Uint8Array(a,b):new Uint8Array(a,b,c)},
fk(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,2)
return new Uint16Array(a,b,c)},
fl(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,4)
return new Uint32Array(a,b,c)},
fj(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,4)
return new Int32Array(a,b,c)},
fh(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,4)
return new Float32Array(a,b,c)},
fi(a,b,c){A.b_(a,b,c)
if(c==null)c=B.a.u(a.byteLength-b,8)
return new Float64Array(a,b,c)},
fg(a,b,c){A.b_(a,b,c)
return c==null?new DataView(a,b):new DataView(a,b,c)},
$iY:1}
A.dk.prototype={$idk:1}
A.ef.prototype={
gaJ(a){if(((a.$flags|0)&2)!==0)return new A.nG(a.buffer)
else return a.buffer},
it(a,b,c,d){var s=A.ag(b,0,c,d,null)
throw A.h(s)},
ea(a,b,c,d){if(b>>>0!==b||b>c)this.it(a,b,c,d)}}
A.nG.prototype={
gfM(a){return this.a.byteLength},
fm(a,b,c){var s=A.r6(this.a,b,c)
s.$flags=3
return s},
fk(a,b,c){var s=A.xy(this.a,b,c)
s.$flags=3
return s},
fl(a,b,c){var s=A.xz(this.a,b,c)
s.$flags=3
return s},
fj(a,b,c){var s=A.xx(this.a,b,c)
s.$flags=3
return s},
fh(a,b,c){var s=A.xv(this.a,b,c)
s.$flags=3
return s},
fi(a,b,c){var s=A.xw(this.a,b,c)
s.$flags=3
return s},
fg(a,b,c){var s=A.xu(this.a,b,c)
s.$flags=3
return s}}
A.h7.prototype={
gW(a){return B.f3},
$iY:1}
A.dm.prototype={
gi(a){return a.length},
f0(a,b,c,d,e){var s,r,q=a.length
this.ea(a,b,q,"start")
this.ea(a,c,q,"end")
if(b>c)throw A.h(A.ag(b,0,c,null,null))
s=c-b
if(e<0)throw A.h(A.aG(e,null))
r=d.length
if(r-e<s)throw A.h(A.aW("Not enough elements"))
if(e!==0||r!==s)d=d.subarray(e,e+s)
a.set(d,b)},
$iaB:1,
$iaS:1}
A.cd.prototype={
h(a,b){A.c1(b,a,a.length)
return a[b]},
m(a,b,c){a.$flags&2&&A.q(a)
A.c1(b,a,a.length)
a[b]=c},
a0(a,b,c,d,e){a.$flags&2&&A.q(a,5)
if(t.dQ.b(d)){this.f0(a,b,c,d,e)
return}this.dV(a,b,c,d,e)},
a_(a,b,c,d){return this.a0(a,b,c,d,0)},
$iv:1,
$ik:1,
$ip:1}
A.aU.prototype={
m(a,b,c){a.$flags&2&&A.q(a)
A.c1(b,a,a.length)
a[b]=c},
a0(a,b,c,d,e){a.$flags&2&&A.q(a,5)
if(t.aj.b(d)){this.f0(a,b,c,d,e)
return}this.dV(a,b,c,d,e)},
a_(a,b,c,d){return this.a0(a,b,c,d,0)},
$iv:1,
$ik:1,
$ip:1}
A.cH.prototype={
gW(a){return B.f4},
I(a,b,c){return new Float32Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1,
$icH:1,
$ibs:1}
A.cI.prototype={
gW(a){return B.f5},
I(a,b,c){return new Float64Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1,
$icI:1,
$icz:1}
A.h8.prototype={
gW(a){return B.f6},
h(a,b){A.c1(b,a,a.length)
return a[b]},
I(a,b,c){return new Int16Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1}
A.cJ.prototype={
gW(a){return B.f7},
h(a,b){A.c1(b,a,a.length)
return a[b]},
I(a,b,c){return new Int32Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1,
$icJ:1,
$ifX:1}
A.h9.prototype={
gW(a){return B.f8},
h(a,b){A.c1(b,a,a.length)
return a[b]},
I(a,b,c){return new Int8Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1}
A.cK.prototype={
gW(a){return B.fb},
h(a,b){A.c1(b,a,a.length)
return a[b]},
I(a,b,c){return new Uint16Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1,
$icK:1,
$im7:1}
A.cL.prototype={
gW(a){return B.fc},
h(a,b){A.c1(b,a,a.length)
return a[b]},
I(a,b,c){return new Uint32Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1,
$icL:1,
$ihy:1}
A.eg.prototype={
gW(a){return B.fd},
gi(a){return a.length},
h(a,b){A.c1(b,a,a.length)
return a[b]},
I(a,b,c){return new Uint8ClampedArray(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1}
A.ce.prototype={
gW(a){return B.fe},
gi(a){return a.length},
h(a,b){A.c1(b,a,a.length)
return a[b]},
I(a,b,c){return new Uint8Array(a.subarray(b,A.aZ(b,c,a.length)))},
a3(a,b){return this.I(a,b,null)},
$iY:1,
$ice:1,
$ial:1}
A.eG.prototype={}
A.eH.prototype={}
A.eI.prototype={}
A.eJ.prototype={}
A.bg.prototype={
j(a){return A.f1(v.typeUniverse,this,a)},
X(a){return A.uF(v.typeUniverse,this,a)}}
A.hU.prototype={}
A.ip.prototype={
p(a){return A.b0(this.a,null)}}
A.hQ.prototype={
p(a){return this.a}}
A.eY.prototype={$ibV:1}
A.ms.prototype={
$1(a){var s=this.a,r=s.a
s.a=null
r.$0()},
$S:12}
A.mr.prototype={
$1(a){var s,r
this.a.a=a
s=this.b
r=this.c
s.firstChild?s.removeChild(r):s.appendChild(r)},
$S:79}
A.mt.prototype={
$0(){this.a.$0()},
$S:24}
A.mu.prototype={
$0(){this.a.$0()},
$S:24}
A.nD.prototype={
hr(a,b){if(self.setTimeout!=null)this.b=self.setTimeout(A.dE(new A.nE(this,b),0),a)
else throw A.h(A.ay("`setTimeout()` not found."))},
ae(){if(self.setTimeout!=null){var s=this.b
if(s==null)return
self.clearTimeout(s)
this.b=null}else throw A.h(A.ay("Canceling a timer."))}}
A.nE.prototype={
$0(){this.a.b=null
this.b.$0()},
$S:0}
A.ev.prototype={
aK(a){var s,r=this
if(a==null)a=r.$ti.c.a(a)
if(!r.b)r.a.b2(a)
else{s=r.a
if(r.$ti.j("a_<1>").b(a))s.e9(a)
else s.bU(a)}},
ck(a,b){var s
if(b==null)b=A.fo(a)
s=this.a
if(this.b)s.ac(new A.au(a,b))
else s.bm(new A.au(a,b))},
$ida:1}
A.nM.prototype={
$1(a){return this.a.$2(0,a)},
$S:19}
A.nN.prototype={
$2(a,b){this.a.$2(1,new A.dU(a,b))},
$S:96}
A.oD.prototype={
$2(a,b){this.a(a,b)},
$S:65}
A.dz.prototype={
gl(){return this.b},
jf(a,b){var s,r,q
a=a
b=b
s=this.a
for(;;)try{r=s(this,a,b)
return r}catch(q){b=q
a=1}},
k(){var s,r,q,p,o=this,n=null,m=0
for(;;){s=o.d
if(s!=null)try{if(s.k()){o.b=s.gl()
return!0}else o.d=null}catch(r){n=r
m=1
o.d=null}q=o.jf(m,n)
if(1===q)return!0
if(0===q){o.b=null
p=o.e
if(p==null||p.length===0){o.a=A.uy
return!1}if(0>=p.length)return A.a(p,-1)
o.a=p.pop()
m=0
n=null
continue}if(2===q){m=0
n=null
continue}if(3===q){n=o.c
o.c=null
p=o.e
if(p==null||p.length===0){o.b=null
o.a=A.uy
throw n
return!1}if(0>=p.length)return A.a(p,-1)
o.a=p.pop()
m=1
continue}throw A.h(A.aW("sync*"))}return!1},
ll(a){var s,r,q=this
if(a instanceof A.b7){s=a.a()
r=q.e
if(r==null)r=q.e=[]
r.push(q.a)
q.a=s
return 2}else{q.d=J.D(a)
return 2}}}
A.b7.prototype={
gn(a){return new A.dz(this.a())}}
A.au.prototype={
p(a){return A.r(this.a)},
$ia4:1,
gbk(){return this.b}}
A.jm.prototype={
$0(){this.c.a(null)
this.b.b3(null)},
$S:0}
A.jo.prototype={
$1(a){var s=this.a
if((s.a.a&30)===0)s.aK(a)},
$S(){return this.b.j("~(0)")}}
A.jn.prototype={
$2(a,b){var s=this.a
if((s.a.a&30)===0)s.ck(a,b)},
$S:18}
A.jl.prototype={
$2(a,b){if(!this.a.b(a))throw A.h(a)
return this.c.$2(a,b)},
$S(){return this.d.j("0/(m,aP)")}}
A.es.prototype={
p(a){var s=this.b.p(0)
return"TimeoutException after "+s+": "+this.a}}
A.dv.prototype={
ck(a,b){if((this.a.a&30)!==0)throw A.h(A.aW("Future already completed"))
this.ac(A.zm(a,b))},
fu(a){return this.ck(a,null)},
$ida:1}
A.b4.prototype={
aK(a){var s=this.a
if((s.a&30)!==0)throw A.h(A.aW("Future already completed"))
s.b2(a)},
jX(){return this.aK(null)},
ac(a){this.a.bm(a)}}
A.eX.prototype={
aK(a){var s=this.a
if((s.a&30)!==0)throw A.h(A.aW("Future already completed"))
s.b3(a)},
ac(a){this.a.ac(a)}}
A.b6.prototype={
kC(a){var s
if((this.c&15)!==6)return!0
s=this.b.b
return s.c7(s,this.d,a.a)},
kk(a){var s,r=this.e,q=null,p=a.a,o=this.b.b
if(t.ng.b(r))q=o.ji(o,r,p,a.b)
else q=o.c7(o,r,p)
try{p=q
return p}catch(s){if(t.do.b(A.aq(s))){if((this.c&1)!==0)throw A.h(A.aG("The error handler of Future.then must return a value of the returned future's type","onError"))
throw A.h(A.aG("The error handler of Future.catchError must return a value of the future's type","onError"))}else throw s}}}
A.A.prototype={
aB(a,b,c){var s,r,q=$.E
if(q===B.j){if(b!=null&&!t.ng.b(b)&&!t.mq.b(b))throw A.h(A.iR(b,"onError",u.c))}else{a=q.c5(q,a)
if(b!=null)b=A.v5(b,q)}s=new A.A(q,c.j("A<0>"))
r=b==null?1:3
this.b1(new A.b6(s,r,a,b,this.$ti.j("@<1>").X(c).j("b6<1,2>")))
return s},
cu(a,b){return this.aB(a,null,b)},
f7(a,b,c){var s=new A.A($.E,c.j("A<0>"))
this.b1(new A.b6(s,19,a,b,this.$ti.j("@<1>").X(c).j("b6<1,2>")))
return s},
fq(a){var s=this.$ti,r=$.E,q=new A.A(r,s)
if(r!==B.j)a=A.v5(a,r)
this.b1(new A.b6(q,2,null,a,s.j("b6<1,1>")))
return q},
bi(a){var s=this.$ti,r=$.E,q=new A.A(r,s)
if(r!==B.j)a=r.b8(r,a)
this.b1(new A.b6(q,8,a,null,s.j("b6<1,1>")))
return q},
jo(a){this.a=this.a&1|16
this.c=a},
bT(a){this.a=a.a&30|this.a&1
this.c=a.c},
b1(a){var s=this,r=s.a
if(r<=3){a.a=s.c
s.c=a}else{if((r&4)!==0){r=s.c
if((r.a&24)===0){r.b1(a)
return}s.bT(r)}r=s.b
r.bv(r,new A.mG(s,a))}},
eR(a){var s,r,q,p,o,n=this,m={}
m.a=a
if(a==null)return
s=n.a
if(s<=3){r=n.c
n.c=a
if(r!=null){q=a.a
for(p=a;q!=null;p=q,q=o)o=q.a
p.a=r}}else{if((s&4)!==0){s=n.c
if((s.a&24)===0){s.eR(a)
return}n.bT(s)}m.a=n.c6(a)
s=n.b
s.bv(s,new A.mL(m,n))}},
br(){var s=this.c
this.c=null
return this.c6(s)},
c6(a){var s,r,q
for(s=a,r=null;s!=null;r=s,s=q){q=s.a
s.a=r}return r},
b3(a){var s,r=this
if(r.$ti.j("a_<1>").b(a))A.mJ(a,r,!0)
else{s=r.br()
r.a=8
r.c=a
A.cV(r,s)}},
bU(a){var s=this,r=s.br()
s.a=8
s.c=a
A.cV(s,r)},
hO(a){var s=this.br()
this.bT(a)
A.cV(this,s)},
ac(a){var s=this.br()
this.jo(a)
A.cV(this,s)},
hN(a,b){this.ac(new A.au(a,b))},
b2(a){if(this.$ti.j("a_<1>").b(a)){this.e9(a)
return}this.e4(a)},
e4(a){var s
this.a^=2
s=this.b
s.bv(s,new A.mI(this,a))},
e9(a){A.mJ(a,this,!1)
return},
bm(a){var s
this.a^=2
s=this.b
s.bv(s,new A.mH(this,a))},
fW(a,b){var s,r,q=this,p={}
if((q.a&24)!==0){p=new A.A($.E,q.$ti)
p.b2(q)
return p}s=$.E
r=new A.A(s,q.$ti)
p.a=null
if(b==null)p.a=A.hx(a,new A.mR(r,a))
else p.a=A.hx(a,new A.mS(r,s,s.b8(s,b)))
q.aB(new A.mT(p,q,r),new A.mU(p,r),t.P)
return r},
l4(a){return this.fW(a,null)},
$ia_:1}
A.mG.prototype={
$0(){A.cV(this.a,this.b)},
$S:0}
A.mL.prototype={
$0(){A.cV(this.b,this.a.a)},
$S:0}
A.mK.prototype={
$0(){A.mJ(this.a.a,this.b,!0)},
$S:0}
A.mI.prototype={
$0(){this.a.bU(this.b)},
$S:0}
A.mH.prototype={
$0(){this.a.ac(this.b)},
$S:0}
A.mO.prototype={
$0(){var s,r,q,p,o,n,m,l,k=this,j=null
try{q=k.a.a
p=q.b.b
j=p.bu(p,q.d)}catch(o){s=A.aq(o)
r=A.bj(o)
if(k.c&&k.b.a.c.a===s){q=k.a
q.c=k.b.a.c}else{q=s
p=r
if(p==null)p=A.fo(q)
n=k.a
n.c=new A.au(q,p)
q=n}q.b=!0
return}if(j instanceof A.A&&(j.a&24)!==0){if((j.a&16)!==0){q=k.a
q.c=j.c
q.b=!0}return}if(j instanceof A.A){m=k.b.a
l=new A.A(m.b,m.$ti)
j.aB(new A.mP(l,m),new A.mQ(l),t.H)
q=k.a
q.c=l
q.b=!1}},
$S:0}
A.mP.prototype={
$1(a){this.a.hO(this.b)},
$S:12}
A.mQ.prototype={
$2(a,b){this.a.ac(new A.au(a,b))},
$S:46}
A.mN.prototype={
$0(){var s,r,q,p,o,n
try{q=this.a
p=q.a
o=p.b.b
q.c=o.c7(o,p.d,this.b)}catch(n){s=A.aq(n)
r=A.bj(n)
q=s
p=r
if(p==null)p=A.fo(q)
o=this.a
o.c=new A.au(q,p)
o.b=!0}},
$S:0}
A.mM.prototype={
$0(){var s,r,q,p,o,n,m,l=this
try{s=l.a.a.c
p=l.b
if(p.a.kC(s)&&p.a.e!=null){p.c=p.a.kk(s)
p.b=!1}}catch(o){r=A.aq(o)
q=A.bj(o)
p=l.a.a.c
if(p.a===r){n=l.b
n.c=p
p=n}else{p=r
n=q
if(n==null)n=A.fo(p)
m=l.b
m.c=new A.au(p,n)
p=m}p.b=!0}},
$S:0}
A.mR.prototype={
$0(){var s=A.ua()
this.a.ac(new A.au(new A.es("Future not completed",this.b),s))},
$S:0}
A.mS.prototype={
$0(){var s,r,q,p,o,n=this
try{q=n.b
n.a.b3(q.bu(q,n.c))}catch(p){s=A.aq(p)
r=A.bj(p)
q=s
o=r
if(o==null)o=A.fo(q)
n.a.ac(new A.au(q,o))}},
$S:0}
A.mT.prototype={
$1(a){var s=this.a.a
if(s.b!=null){s.ae()
this.c.bU(a)}},
$S(){return this.b.$ti.j("ab(1)")}}
A.mU.prototype={
$2(a,b){var s=this.a.a
if(s.b!=null){s.ae()
this.b.ac(new A.au(a,b))}},
$S:46}
A.hK.prototype={}
A.cO.prototype={
Y(a,b){var s=new A.A($.E,t.j_),r=this.dC(null,!0,new A.lh(s),s.gef())
r.a=A.uk(r.d,new A.li(this,b,r,s))
return s},
gi(a){var s={},r=new A.A($.E,t.hy)
s.a=0
this.dC(new A.lj(s,this),!0,new A.lk(s,r),r.gef())
return r}}
A.lh.prototype={
$0(){this.a.b3(null)},
$S:0}
A.li.prototype={
$1(a){A.zX(new A.lf(this.b,a),new A.lg(),A.z0(this.c,this.d))},
$S(){return this.a.$ti.j("~(1)")}}
A.lf.prototype={
$0(){return this.a.$1(this.b)},
$S:0}
A.lg.prototype={
$1(a){},
$S:45}
A.lj.prototype={
$1(a){++this.a.a},
$S(){return this.b.$ti.j("~(1)")}}
A.lk.prototype={
$0(){this.b.b3(this.a.a)},
$S:0}
A.ij.prototype={
giT(){if((this.b&8)===0)return this.a
return this.a.gdi()},
bV(){var s,r=this
if((r.b&8)===0){s=r.a
return s==null?r.a=new A.eL():s}s=r.a.gdi()
return s},
gf5(){var s=this.a
return(this.b&8)!==0?s.gdi():s},
bS(){if((this.b&4)!==0)return new A.ch("Cannot add event after closing")
return new A.ch("Cannot add event while adding a stream")},
ei(){var s=this.c
if(s==null)s=this.c=(this.b&2)!==0?$.fg():new A.A($.E,t.cU)
return s},
A(a,b){var s=this,r=s.b
if(r>=4)throw A.h(s.bS())
if((r&1)!==0)s.bw(b)
else if((r&3)===0)s.bV().A(0,new A.cU(b))},
aV(){var s=this,r=s.b
if((r&4)!==0)return s.ei()
if(r>=4)throw A.h(s.bS())
r=s.b=r|4
if((r&1)!==0)s.d9()
else if((r&3)===0)s.bV().A(0,B.aG)
return s.ei()},
jw(a,b,c,d){var s,r,q,p,o,n,m,l=this
if((l.b&3)!==0)throw A.h(A.aW("Stream has already been listened to."))
s=$.E
r=d?1:0
q=b!=null?32:0
p=A.uk(s,a)
A.yf(s,b)
o=new A.ez(l,p,s.b8(s,c==null?A.An():c),s,r|q)
n=l.giT()
if(((l.b|=1)&8)!==0){m=l.a
m.sdi(o)
m.dH()}else l.a=o
o.jp(n)
o.cZ(new A.ny(l))
return o},
j1(a){var s,r,q,p,o,n,m,l=this,k=null
if((l.b&8)!==0)k=l.a.ae()
l.a=null
l.b=l.b&4294967286|2
s=l.r
if(s!=null)if(k==null)try{r=s.$0()
if(r instanceof A.A)k=r}catch(o){q=A.aq(o)
p=A.bj(o)
n=new A.A($.E,t.cU)
n.bm(new A.au(q,p))
k=n}else k=k.bi(s)
m=new A.nx(l)
if(k!=null)k=k.bi(m)
else m.$0()
return k}}
A.ny.prototype={
$0(){A.rD(this.a.d)},
$S:0}
A.nx.prototype={
$0(){var s=this.a.c
if(s!=null&&(s.a&30)===0)s.b2(null)},
$S:0}
A.hL.prototype={
bw(a){this.gf5().e1(new A.cU(a))},
d9(){this.gf5().e1(B.aG)}}
A.dt.prototype={}
A.b5.prototype={
gR(a){return(A.dp(this.a)^892482866)>>>0},
G(a,b){if(b==null)return!1
if(this===b)return!0
return b instanceof A.b5&&b.a===this.a}}
A.ez.prototype={
eH(){return this.w.j1(this)},
c0(){var s=this.w
if((s.b&8)!==0)s.a.fR()
A.rD(s.e)},
c1(){var s=this.w
if((s.b&8)!==0)s.a.dH()
A.rD(s.f)}}
A.ew.prototype={
jp(a){var s=this
if(a==null)return
s.r=a
if(a.c!=null){s.e=(s.e|128)>>>0
a.bK(s)}},
fR(){var s,r,q=this,p=q.e
if((p&8)!==0)return
s=(p+256|4)>>>0
q.e=s
if(p<256){r=q.r
if(r!=null)if(r.a===1)r.a=3}if((p&4)===0&&(s&64)===0)q.cZ(q.geI())},
dH(){var s=this,r=s.e
if((r&8)!==0)return
if(r>=256){r=s.e=r-256
if(r<256)if((r&128)!==0&&s.r.c!=null)s.r.bK(s)
else{r=(r&4294967291)>>>0
s.e=r
if((r&64)===0)s.cZ(s.geJ())}}},
ae(){var s=this,r=(s.e&4294967279)>>>0
s.e=r
if((r&8)===0)s.e8()
r=s.f
return r==null?$.fg():r},
e8(){var s,r=this,q=r.e=(r.e|8)>>>0
if((q&128)!==0){s=r.r
if(s.a===1)s.a=3}if((q&64)===0)r.r=null
r.f=r.eH()},
c0(){},
c1(){},
eH(){return null},
e1(a){var s,r=this,q=r.r
if(q==null)q=r.r=new A.eL()
q.A(0,a)
s=r.e
if((s&128)===0){s=(s|128)>>>0
r.e=s
if(s<256)q.bK(r)}},
bw(a){var s=this,r=s.e
s.e=(r|64)>>>0
s.d.l1(s.a,a)
s.e=(s.e&4294967231)>>>0
s.eb((r&4)!==0)},
d9(){var s,r=this,q=new A.mv(r)
r.e8()
r.e=(r.e|16)>>>0
s=r.f
if(s!=null&&s!==$.fg())s.bi(q)
else q.$0()},
cZ(a){var s=this,r=s.e
s.e=(r|64)>>>0
a.$0()
s.e=(s.e&4294967231)>>>0
s.eb((r&4)!==0)},
eb(a){var s,r,q=this,p=q.e
if((p&128)!==0&&q.r.c==null){p=q.e=(p&4294967167)>>>0
s=!1
if((p&4)!==0)if(p<256){s=q.r
s=s==null?null:s.c==null
s=s!==!1}if(s){p=(p&4294967291)>>>0
q.e=p}}for(;;a=r){if((p&8)!==0){q.r=null
return}r=(p&4)!==0
if(a===r)break
q.e=(p^64)>>>0
if(r)q.c0()
else q.c1()
p=(q.e&4294967231)>>>0
q.e=p}if((p&128)!==0&&p<256)q.r.bK(q)}}
A.mv.prototype={
$0(){var s=this.a,r=s.e
if((r&16)===0)return
s.e=(r|74)>>>0
s.d.fT(s.c)
s.e=(s.e&4294967231)>>>0},
$S:0}
A.eW.prototype={
dC(a,b,c,d){return this.a.jw(a,d,c,b===!0)}}
A.hN.prototype={
gaZ(){return this.a},
saZ(a){return this.a=a}}
A.cU.prototype={
fS(a){a.bw(this.b)}}
A.mD.prototype={
fS(a){a.d9()},
gaZ(){return null},
saZ(a){throw A.h(A.aW("No events after a done."))}}
A.eL.prototype={
bK(a){var s=this,r=s.a
if(r===1)return
if(r>=1){s.a=1
return}A.BC(new A.n9(s,a))
s.a=1},
A(a,b){var s=this,r=s.c
if(r==null)s.b=s.c=b
else{r.saZ(b)
s.c=b}}}
A.n9.prototype={
$0(){var s,r,q=this.a,p=q.a
q.a=0
if(p===3)return
s=q.b
r=s.gaZ()
q.b=r
if(r==null)q.c=null
s.fS(this.b)},
$S:0}
A.cp.prototype={
gl(){if(this.c)return this.b
return null},
k(){var s,r=this,q=r.a
if(q!=null){if(r.c){s=new A.A($.E,t.g5)
r.b=s
r.c=!1
q.dH()
return s}throw A.h(A.aW("Already waiting for next."))}return r.is()},
is(){var s,r,q=this,p=q.b
if(p!=null){s=new A.A($.E,t.g5)
q.b=s
r=p.dC(q.giL(),!0,q.giN(),q.giP())
if(q.b!=null)q.a=r
return s}return $.vO()},
ae(){var s=this,r=s.a,q=s.b
s.b=null
if(r!=null){s.a=null
if(!s.c)q.b2(!1)
else s.c=!1
return r.ae()}return $.fg()},
iM(a){var s,r,q=this
if(q.a==null)return
s=q.b
q.b=a
q.c=!0
s.b3(!0)
if(q.c){r=q.a
if(r!=null)r.fR()}},
iQ(a,b){var s=this,r=s.a,q=s.b
s.b=s.a=null
if(r!=null)q.ac(new A.au(a,b))
else q.bm(new A.au(a,b))},
iO(){var s=this,r=s.a,q=s.b
s.b=s.a=null
if(r!=null)q.bU(!1)
else q.e4(!1)}}
A.nV.prototype={
$0(){return this.a.ac(this.b)},
$S:0}
A.nU.prototype={
$2(a,b){A.z_(this.a,this.b,new A.au(a,b))},
$S:18}
A.mo.prototype={
l_(a){return this.bu(this,a)},
kZ(a){return this.l_(a,t.z)},
fT(a){var s,r,q,p,o=this
try{q=o.bu(o,a)
return q}catch(p){s=A.aq(p)
r=A.bj(p)
o.bp(o,s,r)}},
l0(a,b){var s,r,q,p,o=this
try{q=o.c7(o,a,b)
return q}catch(p){s=A.aq(p)
r=A.bj(p)
o.bp(o,s,r)}},
l1(a,b){return this.l0(a,b,t.z)},
fo(a,b){return new A.mq(this,this.b8(this,a),b)},
jS(a){return new A.mp(this,this.b8(this,a))},
bp(a,b,c){var s,r,q,p,o,n,m,l=null
if(l==null){A.zW(b,c)
return}s=l.gdL()
r=s.glk()
q=$.E
try{$.E=r
l.kj(s,s.gd4(),a,b,c)
$.E=q}catch(n){p=A.aq(n)
o=A.bj(n)
$.E=q
m=b===p?c:o
r.bp(s,p,m)}},
jk(a,b){var s,r,q=$.E
if(q===a)return b.$0()
s=q
$.E=a
try{q=b.$0()
return q}finally{$.E=s}r=null.gdL()
return null.lm(r,r.gd4(),a,b)},
bu(a,b){return this.jk(a,b,t.z)},
jj(a,b,c){var s,r,q=$.E
if(q===a)return b.$1(c)
s=q
$.E=a
try{q=b.$1(c)
return q}finally{$.E=s}r=null.gdL()
return null.kj(r,r.gd4(),a,b,c)},
c7(a,b,c){var s=t.z
return this.jj(a,b,c,s,s)},
jh(a,b,c,d){var s,r,q=$.E
if(q===a)return b.$2(c,d)
s=q
$.E=a
try{q=b.$2(c,d)
return q}finally{$.E=s}r=null.gdL()
return null.ln(r,r.gd4(),a,b,c,d)},
ji(a,b,c,d){var s=t.z
return this.jh(a,b,c,d,s,s,s)},
j6(a,b){return b},
b8(a,b){return this.j6(a,b,t.z)},
j7(a,b){return b},
c5(a,b){var s=t.z
return this.j7(a,b,s,s)},
j5(a,b){return b},
c4(a,b){var s=t.z
return this.j5(a,b,s,s,s)},
i3(a,b,c){return null},
bv(a,b){A.rC(a,b)
return},
eg(a,b,c){return A.ug(b,B.j!==a?a.fo(c,t.H):c)}}
A.mq.prototype={
$0(){var s=this.a
return s.bu(s,this.b)},
$S(){return this.c.j("0()")}}
A.mp.prototype={
$0(){return this.a.fT(this.b)},
$S:0}
A.or.prototype={
$0(){A.tm(this.a,this.b)},
$S:0}
A.eC.prototype={
gi(a){return this.a},
gC(a){return this.a===0},
gK(a){return this.a!==0},
gZ(){return new A.cW(this,this.$ti.j("cW<1>"))},
gaD(){var s=this.$ti
return A.kB(new A.cW(this,s.j("cW<1>")),new A.mV(this),s.c,s.y[1])},
H(a){var s,r
if(typeof a=="string"&&a!=="__proto__"){s=this.b
return s==null?!1:s[a]!=null}else if(typeof a=="number"&&(a&1073741823)===a){r=this.c
return r==null?!1:r[a]!=null}else return this.hT(a)},
hT(a){var s=this.d
if(s==null)return!1
return this.aN(this.ee(s,a),a)>=0},
h(a,b){var s,r,q
if(typeof b=="string"&&b!=="__proto__"){s=this.b
r=s==null?null:A.up(s,b)
return r}else if(typeof b=="number"&&(b&1073741823)===b){q=this.c
r=q==null?null:A.up(q,b)
return r}else return this.ik(b)},
ik(a){var s,r,q=this.d
if(q==null)return null
s=this.ee(q,a)
r=this.aN(s,a)
return r<0?null:s[r+1]},
m(a,b,c){var s,r,q,p,o,n,m=this
if(typeof b=="string"&&b!=="__proto__"){s=m.b
m.e0(s==null?m.b=A.rh():s,b,c)}else if(typeof b=="number"&&(b&1073741823)===b){r=m.c
m.e0(r==null?m.c=A.rh():r,b,c)}else{q=m.d
if(q==null)q=m.d=A.rh()
p=A.dG(b)&1073741823
o=q[p]
if(o==null){A.ri(q,p,[b,c]);++m.a
m.e=null}else{n=m.aN(o,b)
if(n>=0)o[n+1]=c
else{o.push(b,c);++m.a
m.e=null}}}},
Y(a,b){var s,r,q,p,o,n=this,m=n.ed()
for(s=m.length,r=n.$ti.y[1],q=0;q<s;++q){p=m[q]
o=n.h(0,p)
b.$2(p,o==null?r.a(o):o)
if(m!==n.e)throw A.h(A.a3(n))}},
ed(){var s,r,q,p,o,n,m,l,k,j,i=this,h=i.e
if(h!=null)return h
h=A.aa(i.a,null,!1,t.z)
s=i.b
r=0
if(s!=null){q=Object.getOwnPropertyNames(s)
p=q.length
for(o=0;o<p;++o){h[r]=q[o];++r}}n=i.c
if(n!=null){q=Object.getOwnPropertyNames(n)
p=q.length
for(o=0;o<p;++o){h[r]=+q[o];++r}}m=i.d
if(m!=null){q=Object.getOwnPropertyNames(m)
p=q.length
for(o=0;o<p;++o){l=m[q[o]]
k=l.length
for(j=0;j<k;j+=2){h[r]=l[j];++r}}}return i.e=h},
e0(a,b,c){if(a[b]==null){++this.a
this.e=null}A.ri(a,b,c)},
ee(a,b){return a[A.dG(b)&1073741823]}}
A.mV.prototype={
$1(a){var s=this.a,r=s.h(0,a)
return r==null?s.$ti.y[1].a(r):r},
$S(){return this.a.$ti.j("2(1)")}}
A.eD.prototype={
aN(a,b){var s,r,q
if(a==null)return-1
s=a.length
for(r=0;r<s;r+=2){q=a[r]
if(q==null?b==null:q===b)return r}return-1}}
A.cW.prototype={
gi(a){return this.a.a},
gC(a){return this.a.a===0},
gK(a){return this.a.a!==0},
gn(a){var s=this.a
return new A.hV(s,s.ed(),this.$ti.j("hV<1>"))},
t(a,b){return this.a.H(b)}}
A.hV.prototype={
gl(){var s=this.d
return s==null?this.$ti.c.a(s):s},
k(){var s=this,r=s.b,q=s.c,p=s.a
if(r!==p.e)throw A.h(A.a3(p))
else if(q>=r.length){s.d=null
return!1}else{s.d=r[q]
s.c=q+1
return!0}}}
A.cY.prototype={
gn(a){var s=this,r=new A.i_(s,s.r,A.C(s).j("i_<1>"))
r.c=s.e
return r},
gi(a){return this.a},
gC(a){return this.a===0},
gK(a){return this.a!==0},
t(a,b){var s,r
if(typeof b=="string"&&b!=="__proto__"){s=this.b
if(s==null)return!1
return s[b]!=null}else if(typeof b=="number"&&(b&1073741823)===b){r=this.c
if(r==null)return!1
return r[b]!=null}else return this.hS(b)},
hS(a){var s=this.d
if(s==null)return!1
return this.aN(s[this.cN(a)],a)>=0},
gq(a){var s=this.e
if(s==null)throw A.h(A.aW("No elements"))
return s.a},
gF(a){var s=this.f
if(s==null)throw A.h(A.aW("No elements"))
return s.a},
A(a,b){var s,r,q=this
if(typeof b=="string"&&b!=="__proto__"){s=q.b
return q.e_(s==null?q.b=A.rj():s,b)}else if(typeof b=="number"&&(b&1073741823)===b){r=q.c
return q.e_(r==null?q.c=A.rj():r,b)}else return q.hs(b)},
hs(a){var s,r,q=this,p=q.d
if(p==null)p=q.d=A.rj()
s=q.cN(a)
r=p[s]
if(r==null)p[s]=[q.d3(a)]
else{if(q.aN(r,a)>=0)return!1
r.push(q.d3(a))}return!0},
U(a,b){var s=this
if(typeof b=="string"&&b!=="__proto__")return s.eX(s.b,b)
else if(typeof b=="number"&&(b&1073741823)===b)return s.eX(s.c,b)
else return s.j8(b)},
j8(a){var s,r,q,p,o=this,n=o.d
if(n==null)return!1
s=o.cN(a)
r=n[s]
q=o.aN(r,a)
if(q<0)return!1
p=r.splice(q,1)[0]
if(0===r.length)delete n[s]
o.f9(p)
return!0},
S(a){var s=this
if(s.a>0){s.b=s.c=s.d=s.e=s.f=null
s.a=0
s.d0()}},
e_(a,b){if(a[b]!=null)return!1
a[b]=this.d3(b)
return!0},
eX(a,b){var s
if(a==null)return!1
s=a[b]
if(s==null)return!1
this.f9(s)
delete a[b]
return!0},
d0(){this.r=this.r+1&1073741823},
d3(a){var s,r=this,q=new A.n3(a)
if(r.e==null)r.e=r.f=q
else{s=r.f
s.toString
q.c=s
r.f=s.b=q}++r.a
r.d0()
return q},
f9(a){var s=this,r=a.c,q=a.b
if(r==null)s.e=q
else r.b=q
if(q==null)s.f=r
else q.c=r;--s.a
s.d0()},
cN(a){return J.W(a)&1073741823},
aN(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;++r)if(J.j(a[r].a,b))return r
return-1}}
A.n3.prototype={}
A.i_.prototype={
gl(){var s=this.d
return s==null?this.$ti.c.a(s):s},
k(){var s=this,r=s.c,q=s.a
if(s.b!==q.r)throw A.h(A.a3(q))
else if(r==null){s.d=null
return!1}else{s.d=r.a
s.c=r.b
return!0}}}
A.y.prototype={
gn(a){return new A.ad(a,this.gi(a),A.aJ(a).j("ad<y.E>"))},
T(a,b){return this.h(a,b)},
Y(a,b){var s,r=this.gi(a)
for(s=0;s<r;++s){b.$1(this.h(a,s))
if(r!==this.gi(a))throw A.h(A.a3(a))}},
gC(a){return this.gi(a)===0},
gK(a){return!this.gC(a)},
gq(a){if(this.gi(a)===0)throw A.h(A.ai())
return this.h(a,0)},
gF(a){if(this.gi(a)===0)throw A.h(A.ai())
return this.h(a,this.gi(a)-1)},
t(a,b){var s,r=this.gi(a)
for(s=0;s<r;++s){if(J.j(this.h(a,s),b))return!0
if(r!==this.gi(a))throw A.h(A.a3(a))}return!1},
a4(a,b){var s,r=this.gi(a)
for(s=0;s<r;++s){if(!b.$1(this.h(a,s)))return!1
if(r!==this.gi(a))throw A.h(A.a3(a))}return!0},
aa(a,b){var s,r=this.gi(a)
for(s=0;s<r;++s){if(b.$1(this.h(a,s)))return!0
if(r!==this.gi(a))throw A.h(A.a3(a))}return!1},
aj(a,b){var s
if(this.gi(a)===0)return""
s=A.rb("",a,b)
return s.charCodeAt(0)==0?s:s},
dJ(a,b){return new A.aY(a,b,A.aJ(a).j("aY<y.E>"))},
dK(a,b){return new A.bX(a,b.j("bX<0>"))},
aY(a,b,c){return new A.aT(a,b,A.aJ(a).j("@<y.E>").X(c).j("aT<1,2>"))},
dw(a,b,c){var s,r,q=this.gi(a)
for(s=b,r=0;r<q;++r){s=c.$2(s,this.h(a,r))
if(q!==this.gi(a))throw A.h(A.a3(a))}return s},
cn(a,b,c){return this.dw(a,b,c,t.z)},
V(a,b){return A.aX(a,b,null,A.aJ(a).j("y.E"))},
an(a,b){return A.aX(a,0,A.bB(b,"count",t.S),A.aJ(a).j("y.E"))},
fY(a){var s,r=A.tQ(A.aJ(a).j("y.E"))
for(s=0;s<this.gi(a);++s)r.A(0,this.h(a,s))
return r},
A(a,b){var s=this.gi(a)
this.si(a,s+1)
this.m(a,s,b)},
cj(a,b){return new A.bE(a,A.aJ(a).j("@<y.E>").X(b).j("bE<1,2>"))},
I(a,b,c){var s,r=this.gi(a)
if(c==null)c=r
A.av(b,c,r)
s=A.T(this.bI(a,b,c),A.aJ(a).j("y.E"))
return s},
a3(a,b){return this.I(a,b,null)},
bI(a,b,c){A.av(b,c,this.gi(a))
return A.aX(a,b,c,A.aJ(a).j("y.E"))},
a7(a,b,c,d){var s,r=d==null?A.aJ(a).j("y.E").a(d):d
A.av(b,c,this.gi(a))
for(s=b;s<c;++s)this.m(a,s,r)},
a0(a,b,c,d,e){var s,r,q,p,o
A.av(b,c,this.gi(a))
s=c-b
if(s===0)return
A.aj(e,"skipCount")
if(t.j.b(d)){r=e
q=d}else{q=J.ct(d,e).bg(0,!1)
r=0}p=J.l(q)
if(r+s>p.gi(q))throw A.h(A.tE())
if(r<b)for(o=s-1;o>=0;--o)this.m(a,b+o,p.h(q,r+o))
else for(o=0;o<s;++o)this.m(a,b+o,p.h(q,r+o))},
a_(a,b,c,d){return this.a0(a,b,c,d,0)},
bb(a,b,c){var s
if(c<0)c=0
for(s=c;s<this.gi(a);++s)if(J.j(this.h(a,s),b))return s
return-1},
bL(a,b,c){var s,r
if(t.j.b(c))this.a_(a,b,b+c.length,c)
else for(s=J.D(c);s.k();b=r){r=b+1
this.m(a,b,s.gl())}},
p(a){return A.r0(a,"[","]")},
$iv:1,
$ik:1,
$ip:1}
A.I.prototype={
bA(a,b,c){var s=A.C(this)
return A.tS(this,s.j("I.K"),s.j("I.V"),b,c)},
Y(a,b){var s,r,q,p
for(s=this.gZ(),s=s.gn(s),r=A.C(this).j("I.V");s.k();){q=s.gl()
p=this.h(0,q)
b.$2(q,p==null?r.a(p):p)}},
ga6(){return this.gZ().aY(0,new A.ko(this),A.C(this).j("ao<I.K,I.V>"))},
H(a){return this.gZ().t(0,a)},
gi(a){var s=this.gZ()
return s.gi(s)},
gC(a){var s=this.gZ()
return s.gC(s)},
gK(a){var s=this.gZ()
return s.gK(s)},
gaD(){return new A.eF(this,A.C(this).j("eF<I.K,I.V>"))},
p(a){return A.r5(this)},
$iX:1}
A.ko.prototype={
$1(a){var s=this.a,r=s.h(0,a)
if(r==null)r=A.C(s).j("I.V").a(r)
return new A.ao(a,r,A.C(s).j("ao<I.K,I.V>"))},
$S(){return A.C(this.a).j("ao<I.K,I.V>(I.K)")}}
A.kp.prototype={
$2(a,b){var s,r=this.a
if(!r.a)this.b.a+=", "
r.a=!1
r=this.b
s=A.r(a)
r.a=(r.a+=s)+": "
s=A.r(b)
r.a+=s},
$S:44}
A.eF.prototype={
gi(a){var s=this.a
return s.gi(s)},
gC(a){var s=this.a
return s.gC(s)},
gK(a){var s=this.a
return s.gK(s)},
gq(a){var s=this.a,r=s.gZ()
r=s.h(0,r.gq(r))
return r==null?this.$ti.y[1].a(r):r},
gF(a){var s=this.a,r=s.gZ()
r=s.h(0,r.gF(r))
return r==null?this.$ti.y[1].a(r):r},
gn(a){var s=this.a,r=s.gZ()
return new A.i0(r.gn(r),s,this.$ti.j("i0<1,2>"))}}
A.i0.prototype={
k(){var s=this,r=s.a
if(r.k()){s.c=s.b.h(0,r.gl())
return!0}s.c=null
return!1},
gl(){var s=this.c
return s==null?this.$ti.y[1].a(s):s}}
A.bQ.prototype={
gC(a){return this.gi(this)===0},
gK(a){return this.gi(this)!==0},
p(a){return A.r0(this,"{","}")},
an(a,b){return A.uf(this,b,A.C(this).c)},
V(a,b){return A.u9(this,b,A.C(this).c)},
gq(a){var s=this.gn(this)
if(!s.k())throw A.h(A.ai())
return s.gl()},
gF(a){var s,r=this.gn(this)
if(!r.k())throw A.h(A.ai())
do s=r.gl()
while(r.k())
return s},
T(a,b){var s,r
A.aj(b,"index")
s=this.gn(this)
for(r=b;s.k();){if(r===0)return s.gl();--r}throw A.h(A.jS(b,b-r,this,"index"))},
$iv:1,
$ik:1,
$icN:1}
A.eS.prototype={}
A.hX.prototype={
h(a,b){var s,r=this.b
if(r==null)return this.c.h(0,b)
else if(typeof b!="string")return null
else{s=r[b]
return typeof s=="undefined"?this.iX(b):s}},
gi(a){return this.b==null?this.c.a:this.b4().length},
gC(a){return this.gi(0)===0},
gK(a){return this.gi(0)>0},
gZ(){if(this.b==null){var s=this.c
return new A.aC(s,A.C(s).j("aC<1>"))}return new A.hY(this)},
gaD(){var s,r=this
if(r.b==null){s=r.c
return new A.bf(s,A.C(s).j("bf<2>"))}return A.kB(r.b4(),new A.n_(r),t.N,t.z)},
m(a,b,c){var s,r,q=this
if(q.b==null)q.c.m(0,b,c)
else if(q.H(b)){s=q.b
s[b]=c
r=q.a
if(r==null?s!=null:r!==s)r[b]=null}else q.jE().m(0,b,c)},
H(a){if(this.b==null)return this.c.H(a)
if(typeof a!="string")return!1
return Object.prototype.hasOwnProperty.call(this.a,a)},
Y(a,b){var s,r,q,p,o=this
if(o.b==null)return o.c.Y(0,b)
s=o.b4()
for(r=0;r<s.length;++r){q=s[r]
p=o.b[q]
if(typeof p=="undefined"){p=A.o1(o.a[q])
o.b[q]=p}b.$2(q,p)
if(s!==o.c)throw A.h(A.a3(o))}},
b4(){var s=this.c
if(s==null)s=this.c=A.b(Object.keys(this.a),t.s)
return s},
jE(){var s,r,q,p,o,n=this
if(n.b==null)return n.c
s=A.u(t.N,t.z)
r=n.b4()
for(q=0;p=r.length,q<p;++q){o=r[q]
s.m(0,o,n.h(0,o))}if(p===0)r.push("")
else B.c.S(r)
n.a=n.b=null
return n.c=s},
iX(a){var s
if(!Object.prototype.hasOwnProperty.call(this.a,a))return null
s=A.o1(this.a[a])
return this.b[a]=s}}
A.n_.prototype={
$1(a){return this.a.h(0,a)},
$S:49}
A.hY.prototype={
gi(a){return this.a.gi(0)},
T(a,b){var s=this.a
if(s.b==null)s=s.gZ().T(0,b)
else{s=s.b4()
if(!(b>=0&&b<s.length))return A.a(s,b)
s=s[b]}return s},
gn(a){var s=this.a
if(s.b==null){s=s.gZ()
s=s.gn(s)}else{s=s.b4()
s=new J.bl(s,s.length,A.a2(s).j("bl<1>"))}return s},
t(a,b){return this.a.H(b)}}
A.nI.prototype={
$0(){var s,r
try{s=new TextDecoder("utf-8",{fatal:true})
return s}catch(r){}return null},
$S:42}
A.nH.prototype={
$0(){var s,r
try{s=new TextDecoder("utf-8",{fatal:false})
return s}catch(r){}return null},
$S:42}
A.fz.prototype={}
A.fC.prototype={}
A.j4.prototype={}
A.dh.prototype={
p(a){var s=A.fL(this.a)
return(this.b!=null?"Converting object to an encodable object failed:":"Converting object did not return an encodable object:")+" "+s}}
A.h0.prototype={
p(a){return"Cyclic error in JSON stringify"}}
A.jZ.prototype={
cm(a,b){var s=A.zO(a,this.gk0().a)
return s},
aL(a,b){var s=A.yn(a,this.gk7().b,null)
return s},
gk7(){return B.bP},
gk0(){return B.bO}}
A.k0.prototype={}
A.k_.prototype={}
A.n1.prototype={
h3(a){var s,r,q,p,o,n,m=a.length
for(s=this.c,r=0,q=0;q<m;++q){p=a.charCodeAt(q)
if(p>92){if(p>=55296){o=p&64512
if(o===55296){n=q+1
n=!(n<m&&(a.charCodeAt(n)&64512)===56320)}else n=!1
if(!n)if(o===56320){o=q-1
o=!(o>=0&&(a.charCodeAt(o)&64512)===55296)}else o=!1
else o=!0
if(o){if(q>r)s.a+=B.d.a5(a,r,q)
r=q+1
o=A.G(92)
s.a+=o
o=A.G(117)
s.a+=o
o=A.G(100)
s.a+=o
o=p>>>8&15
o=A.G(o<10?48+o:87+o)
s.a+=o
o=p>>>4&15
o=A.G(o<10?48+o:87+o)
s.a+=o
o=p&15
o=A.G(o<10?48+o:87+o)
s.a+=o}}continue}if(p<32){if(q>r)s.a+=B.d.a5(a,r,q)
r=q+1
o=A.G(92)
s.a+=o
switch(p){case 8:o=A.G(98)
s.a+=o
break
case 9:o=A.G(116)
s.a+=o
break
case 10:o=A.G(110)
s.a+=o
break
case 12:o=A.G(102)
s.a+=o
break
case 13:o=A.G(114)
s.a+=o
break
default:o=A.G(117)
s.a+=o
o=A.G(48)
s.a=(s.a+=o)+o
o=p>>>4&15
o=A.G(o<10?48+o:87+o)
s.a+=o
o=p&15
o=A.G(o<10?48+o:87+o)
s.a+=o
break}}else if(p===34||p===92){if(q>r)s.a+=B.d.a5(a,r,q)
r=q+1
o=A.G(92)
s.a+=o
o=A.G(p)
s.a+=o}}if(r===0)s.a+=a
else if(r<m)s.a+=B.d.a5(a,r,m)},
cM(a){var s,r,q,p
for(s=this.a,r=s.length,q=0;q<r;++q){p=s[q]
if(a==null?p==null:a===p)throw A.h(new A.h0(a,null))}s.push(a)},
cw(a){var s,r,q,p,o=this
if(o.h2(a))return
o.cM(a)
try{s=o.b.$1(a)
if(!o.h2(s)){q=A.tL(a,null,o.geL())
throw A.h(q)}q=o.a
if(0>=q.length)return A.a(q,-1)
q.pop()}catch(p){r=A.aq(p)
q=A.tL(a,r,o.geL())
throw A.h(q)}},
h2(a){var s,r,q=this
if(typeof a=="number"){if(!isFinite(a))return!1
q.c.a+=B.b.p(a)
return!0}else if(a===!0){q.c.a+="true"
return!0}else if(a===!1){q.c.a+="false"
return!0}else if(a==null){q.c.a+="null"
return!0}else if(typeof a=="string"){s=q.c
s.a+='"'
q.h3(a)
s.a+='"'
return!0}else if(t.j.b(a)){q.cM(a)
q.lh(a)
s=q.a
if(0>=s.length)return A.a(s,-1)
s.pop()
return!0}else if(t.f.b(a)){q.cM(a)
r=q.li(a)
s=q.a
if(0>=s.length)return A.a(s,-1)
s.pop()
return r}else return!1},
lh(a){var s,r,q=this.c
q.a+="["
s=J.l(a)
if(s.gK(a)){this.cw(s.h(a,0))
for(r=1;r<s.gi(a);++r){q.a+=","
this.cw(s.h(a,r))}}q.a+="]"},
li(a){var s,r,q,p,o,n,m=this,l={}
if(a.gC(a)){m.c.a+="{}"
return!0}s=a.gi(a)*2
r=A.aa(s,null,!1,t.X)
q=l.a=0
l.b=!0
a.Y(0,new A.n2(l,r))
if(!l.b)return!1
p=m.c
p.a+="{"
for(o='"';q<s;q+=2,o=',"'){p.a+=o
m.h3(A.af(r[q]))
p.a+='":'
n=q+1
if(!(n<s))return A.a(r,n)
m.cw(r[n])}p.a+="}"
return!0}}
A.n2.prototype={
$2(a,b){var s,r,q,p,o
if(typeof a!="string")this.a.b=!1
s=this.b
r=this.a
q=r.a
p=r.a=q+1
o=s.length
if(!(q<o))return A.a(s,q)
s[q]=a
r.a=p+1
if(!(p<o))return A.a(s,p)
s[p]=b},
$S:44}
A.n0.prototype={
geL(){var s=this.c.a
return s.charCodeAt(0)==0?s:s}}
A.m8.prototype={
fw(a,b){return(b===!0?B.fg:B.ff).dr(a)},
cl(a){return this.fw(a,null)}}
A.m9.prototype={
dr(a){var s,r,q,p=a.length,o=A.av(0,null,p)
if(o===0)return new Uint8Array(0)
s=new Uint8Array(o*3)
r=new A.nJ(s)
if(r.ie(a,0,o)!==o){q=o-1
if(!(q>=0&&q<p))return A.a(a,q)
r.dk()}return B.Q.I(s,0,r.b)}}
A.nJ.prototype={
dk(){var s,r=this,q=r.c,p=r.b,o=r.b=p+1
q.$flags&2&&A.q(q)
s=q.length
if(!(p<s))return A.a(q,p)
q[p]=239
p=r.b=o+1
if(!(o<s))return A.a(q,o)
q[o]=191
r.b=p+1
if(!(p<s))return A.a(q,p)
q[p]=189},
jJ(a,b){var s,r,q,p,o,n=this
if((b&64512)===56320){s=65536+((a&1023)<<10)|b&1023
r=n.c
q=n.b
p=n.b=q+1
r.$flags&2&&A.q(r)
o=r.length
if(!(q<o))return A.a(r,q)
r[q]=s>>>18|240
q=n.b=p+1
if(!(p<o))return A.a(r,p)
r[p]=s>>>12&63|128
p=n.b=q+1
if(!(q<o))return A.a(r,q)
r[q]=s>>>6&63|128
n.b=p+1
if(!(p<o))return A.a(r,p)
r[p]=s&63|128
return!0}else{n.dk()
return!1}},
ie(a,b,c){var s,r,q,p,o,n,m,l,k=this
if(b!==c){s=c-1
if(!(s>=0&&s<a.length))return A.a(a,s)
s=(a.charCodeAt(s)&64512)===55296}else s=!1
if(s)--c
for(s=k.c,r=s.$flags|0,q=s.length,p=a.length,o=b;o<c;++o){if(!(o<p))return A.a(a,o)
n=a.charCodeAt(o)
if(n<=127){m=k.b
if(m>=q)break
k.b=m+1
r&2&&A.q(s)
s[m]=n}else{m=n&64512
if(m===55296){if(k.b+4>q)break
m=o+1
if(!(m<p))return A.a(a,m)
if(k.jJ(n,a.charCodeAt(m)))o=m}else if(m===56320){if(k.b+3>q)break
k.dk()}else if(n<=2047){m=k.b
l=m+1
if(l>=q)break
k.b=l
r&2&&A.q(s)
if(!(m<q))return A.a(s,m)
s[m]=n>>>6|192
k.b=l+1
s[l]=n&63|128}else{m=k.b
if(m+2>=q)break
l=k.b=m+1
r&2&&A.q(s)
if(!(m<q))return A.a(s,m)
s[m]=n>>>12|224
m=k.b=l+1
if(!(l<q))return A.a(s,l)
s[l]=n>>>6&63|128
k.b=m+1
if(!(m<q))return A.a(s,m)
s[m]=n&63|128}}}return o}}
A.hE.prototype={
dr(a){return new A.f2(this.a).cO(a,0,null,!0)}}
A.f2.prototype={
cO(a,b,c,d){var s,r,q,p,o,n,m=this,l=A.av(b,c,a.length)
if(b===l)return""
if(a instanceof Uint8Array){s=a
r=s
q=0}else{r=A.yN(a,b,l)
l-=b
q=b
b=0}if(l-b>=15){p=m.a
o=A.yM(p,r,b,l)
if(o!=null){if(!p)return o
if(o.indexOf("\ufffd")<0)return o}}o=m.cQ(r,b,l,!0)
p=m.b
if((p&1)!==0){n=A.yO(p)
m.b=0
throw A.h(A.bH(n,a,q+m.c))}return o},
cQ(a,b,c,d){var s,r,q=this
if(c-b>1000){s=B.a.u(b+c,2)
r=q.cQ(a,b,s,!1)
if((q.b&1)!==0)return r
return r+q.cQ(a,s,c,d)}return q.k_(a,b,c,d)},
k_(a,b,a0,a1){var s,r,q,p,o,n,m,l,k=this,j="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFFFFFFFFFFFFFFFFGGGGGGGGGGGGGGGGHHHHHHHHHHHHHHHHHHHHHHHHHHHIHHHJEEBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBKCCCCCCCCCCCCDCLONNNMEEEEEEEEEEE",i=" \x000:XECCCCCN:lDb \x000:XECCCCCNvlDb \x000:XECCCCCN:lDb AAAAA\x00\x00\x00\x00\x00AAAAA00000AAAAA:::::AAAAAGG000AAAAA00KKKAAAAAG::::AAAAA:IIIIAAAAA000\x800AAAAA\x00\x00\x00\x00 AAAAA",h=65533,g=k.b,f=k.c,e=new A.bx(""),d=b+1,c=a.length
if(!(b>=0&&b<c))return A.a(a,b)
s=a[b]
A:for(r=k.a;;){for(;;d=o){if(!(s>=0&&s<256))return A.a(j,s)
q=j.charCodeAt(s)&31
f=g<=32?s&61694>>>q:(s&63|f<<6)>>>0
p=g+q
if(!(p>=0&&p<144))return A.a(i,p)
g=i.charCodeAt(p)
if(g===0){p=A.G(f)
e.a+=p
if(d===a0)break A
break}else if((g&1)!==0){if(r)switch(g){case 69:case 67:p=A.G(h)
e.a+=p
break
case 65:p=A.G(h)
e.a+=p;--d
break
default:p=A.G(h)
e.a=(e.a+=p)+p
break}else{k.b=g
k.c=d-1
return""}g=0}if(d===a0)break A
o=d+1
if(!(d>=0&&d<c))return A.a(a,d)
s=a[d]}o=d+1
if(!(d>=0&&d<c))return A.a(a,d)
s=a[d]
if(s<128){for(;;){if(!(o<a0)){n=a0
break}m=o+1
if(!(o>=0&&o<c))return A.a(a,o)
s=a[o]
if(s>=128){n=m-1
o=m
break}o=m}if(n-d<20)for(l=d;l<n;++l){if(!(l<c))return A.a(a,l)
p=A.G(a[l])
e.a+=p}else{p=A.aQ(a,d,n)
e.a+=p}if(n===a0)break A
d=o}else d=o}if(a1&&g>32)if(r){c=A.G(h)
e.a+=c}else{k.b=77
k.c=a0
return""}k.b=g
k.c=f
c=e.a
return c.charCodeAt(0)==0?c:c}}
A.fD.prototype={
G(a,b){var s
if(b==null)return!1
s=!1
if(b instanceof A.fD)if(this.a===b.a)s=this.b===b.b
return s},
gR(a){return A.ej(this.a,this.b,B.e,B.e,B.e,B.e,B.e)},
a1(a,b){var s=B.a.a1(this.a,b.a)
if(s!==0)return s
return B.a.a1(this.b,b.b)},
p(a){var s=this,r=A.wD(A.xS(s)),q=A.fE(A.xQ(s)),p=A.fE(A.xM(s)),o=A.fE(A.xN(s)),n=A.fE(A.xP(s)),m=A.fE(A.xR(s)),l=A.tg(A.xO(s)),k=s.b,j=k===0?"":A.tg(k)
return r+"-"+q+"-"+p+" "+o+":"+n+":"+m+"."+l+j+"Z"}}
A.bq.prototype={
G(a,b){if(b==null)return!1
return b instanceof A.bq&&this.a===b.a},
gR(a){return B.a.gR(this.a)},
a1(a,b){return B.a.a1(this.a,b.a)},
p(a){var s,r,q,p,o,n=this.a,m=B.a.u(n,36e8),l=n%36e8
if(n<0){m=0-m
n=0-l
s="-"}else{n=l
s=""}r=B.a.u(n,6e7)
n%=6e7
q=r<10?"0":""
p=B.a.u(n,1e6)
o=p<10?"0":""
return s+m+":"+q+r+":"+o+p+"."+B.d.kG(B.a.p(n%1e6),6,"0")}}
A.mE.prototype={
p(a){return this.av()}}
A.a4.prototype={
gbk(){return A.xL(this)}}
A.fm.prototype={
p(a){var s=this.a
if(s!=null)return"Assertion failed: "+A.fL(s)
return"Assertion failed"}}
A.bV.prototype={}
A.be.prototype={
gcU(){return"Invalid argument"+(!this.a?"(s)":"")},
gcT(){return""},
p(a){var s=this,r=s.c,q=r==null?"":" ("+r+")",p=s.d,o=p==null?"":": "+A.r(p),n=s.gcU()+q+o
if(!s.a)return n
return n+s.gcT()+": "+A.fL(s.gdB())},
gdB(){return this.b}}
A.cf.prototype={
gdB(){return this.b},
gcU(){return"RangeError"},
gcT(){var s,r=this.e,q=this.f
if(r==null)s=q!=null?": Not less than or equal to "+A.r(q):""
else if(q==null)s=": Not greater than or equal to "+A.r(r)
else if(q>r)s=": Not in inclusive range "+A.r(r)+".."+A.r(q)
else s=q<r?": Valid value range is empty":": Only valid value is "+A.r(r)
return s}}
A.fW.prototype={
gdB(){return this.b},
gcU(){return"RangeError"},
gcT(){if(this.b<0)return": index must not be negative"
var s=this.f
if(s===0)return": no indices are valid"
return": index should be less than "+s},
$icf:1,
gi(a){return this.f}}
A.et.prototype={
p(a){return"Unsupported operation: "+this.a}}
A.hz.prototype={
p(a){return"UnimplementedError: "+this.a}}
A.ch.prototype={
p(a){return"Bad state: "+this.a}}
A.fB.prototype={
p(a){var s=this.a
if(s==null)return"Concurrent modification during iteration."
return"Concurrent modification during iteration: "+A.fL(s)+"."}}
A.ha.prototype={
p(a){return"Out of Memory"},
gbk(){return null},
$ia4:1}
A.en.prototype={
p(a){return"Stack Overflow"},
gbk(){return null},
$ia4:1}
A.mF.prototype={
p(a){return"Exception: "+this.a}}
A.a7.prototype={
p(a){var s,r,q,p,o,n,m,l,k,j,i,h=this.a,g=""!==h?"FormatException: "+h:"FormatException",f=this.c,e=this.b
if(typeof e=="string"){if(f!=null)s=f<0||f>e.length
else s=!1
if(s)f=null
if(f==null){if(e.length>78)e=B.d.a5(e,0,75)+"..."
return g+"\n"+e}for(r=e.length,q=1,p=0,o=!1,n=0;n<f;++n){if(!(n<r))return A.a(e,n)
m=e.charCodeAt(n)
if(m===10){if(p!==n||!o)++q
p=n+1
o=!1}else if(m===13){++q
p=n+1
o=!0}}g=q>1?g+(" (at line "+q+", character "+(f-p+1)+")\n"):g+(" (at character "+(f+1)+")\n")
for(n=f;n<r;++n){if(!(n>=0))return A.a(e,n)
m=e.charCodeAt(n)
if(m===10||m===13){r=n
break}}l=""
if(r-p>78){k="..."
if(f-p<75){j=p+75
i=p}else{if(r-f<75){i=r-75
j=r
k=""}else{i=f-36
j=f+36}l="..."}}else{j=r
i=p
k=""}return g+l+B.d.a5(e,i,j)+k+"\n"+B.d.ap(" ",f-i+l.length)+"^\n"}else return f!=null?g+(" (at offset "+A.r(f)+")"):g}}
A.k.prototype={
cj(a,b){return A.d7(this,A.C(this).j("k.E"),b)},
aY(a,b,c){return A.kB(this,b,A.C(this).j("k.E"),c)},
dJ(a,b){return new A.aY(this,b,A.C(this).j("aY<k.E>"))},
dK(a,b){return new A.bX(this,b.j("bX<0>"))},
t(a,b){var s
for(s=this.gn(this);s.k();)if(J.j(s.gl(),b))return!0
return!1},
Y(a,b){var s
for(s=this.gn(this);s.k();)b.$1(s.gl())},
a4(a,b){var s
for(s=this.gn(this);s.k();)if(!b.$1(s.gl()))return!1
return!0},
aj(a,b){var s,r,q=this.gn(this)
if(!q.k())return""
s=J.bk(q.gl())
if(!q.k())return s
if(b.length===0){r=s
do r+=J.bk(q.gl())
while(q.k())}else{r=s
do r=r+b+J.bk(q.gl())
while(q.k())}return r.charCodeAt(0)==0?r:r},
aa(a,b){var s
for(s=this.gn(this);s.k();)if(b.$1(s.gl()))return!0
return!1},
bg(a,b){var s=A.C(this).j("k.E")
if(b)s=A.T(this,s)
else{s=A.T(this,s)
s.$flags=1
s=s}return s},
fX(a){return this.bg(0,!0)},
gi(a){var s,r=this.gn(this)
for(s=0;r.k();)++s
return s},
gC(a){return!this.gn(this).k()},
gK(a){return!this.gC(this)},
an(a,b){return A.uf(this,b,A.C(this).j("k.E"))},
V(a,b){return A.u9(this,b,A.C(this).j("k.E"))},
gq(a){var s=this.gn(this)
if(!s.k())throw A.h(A.ai())
return s.gl()},
gF(a){var s,r=this.gn(this)
if(!r.k())throw A.h(A.ai())
do s=r.gl()
while(r.k())
return s},
T(a,b){var s,r
A.aj(b,"index")
s=this.gn(this)
for(r=b;s.k();){if(r===0)return s.gl();--r}throw A.h(A.jS(b,b-r,this,"index"))},
p(a){return A.xa(this,"(",")")}}
A.ao.prototype={
p(a){return"MapEntry("+A.r(this.a)+": "+A.r(this.b)+")"}}
A.ab.prototype={
gR(a){return A.m.prototype.gR.call(this,0)},
p(a){return"null"}}
A.m.prototype={$im:1,
G(a,b){return this===b},
gR(a){return A.dp(this)},
p(a){return"Instance of '"+A.hf(this)+"'"},
gW(a){return A.AV(this)},
toString(){return this.p(this)}}
A.il.prototype={
p(a){return""},
$iaP:1}
A.ap.prototype={
gn(a){return new A.cM(this.a)},
gF(a){var s,r,q,p=this.a,o=p.length
if(o===0)throw A.h(A.aW("No elements."))
s=o-1
if(!(s>=0))return A.a(p,s)
r=p.charCodeAt(s)
if((r&64512)===56320&&o>1){s=o-2
if(!(s>=0))return A.a(p,s)
q=p.charCodeAt(s)
if((q&64512)===55296)return A.uO(q,r)}return r}}
A.cM.prototype={
gl(){return this.d},
k(){var s,r,q,p=this,o=p.b=p.c,n=p.a,m=n.length
if(o===m){p.d=-1
return!1}if(!(o<m))return A.a(n,o)
s=n.charCodeAt(o)
r=o+1
if((s&64512)===55296&&r<m){if(!(r<m))return A.a(n,r)
q=n.charCodeAt(r)
if((q&64512)===56320){p.c=r+1
p.d=A.uO(s,q)
return!0}}p.c=r
p.d=s
return!0}}
A.bx.prototype={
gi(a){return this.a.length},
p(a){var s=this.a
return s.charCodeAt(0)==0?s:s}}
A.kJ.prototype={
p(a){return"Promise was rejected with a value of `"+(this.a?"undefined":"null")+"`."}}
A.qv.prototype={
$1(a){return this.a.aK(a)},
$S:19}
A.qw.prototype={
$1(a){if(a==null)return this.a.fu(new A.kJ(a===undefined))
return this.a.fu(a)},
$S:19}
A.q_.prototype={
$1(a){var s,r,q,p,o,n,m,l,k,j,i,h
if(A.v1(a))return a
s=this.a
a.toString
if(s.H(a))return s.h(0,a)
if(a instanceof Date){r=a.getTime()
if(r<-864e13||r>864e13)A.Z(A.ag(r,-864e13,864e13,"millisecondsSinceEpoch",null))
return new A.fD(r,0,!0)}if(a instanceof RegExp)throw A.h(A.aG("structured clone of RegExp",null))
if(a instanceof Promise)return A.fd(a,t.X)
q=Object.getPrototypeOf(a)
if(q===Object.prototype||q===null){p=t.X
o=A.u(p,p)
s.m(0,a,o)
n=Object.keys(a)
m=[]
for(s=J.S(n),p=s.gn(n);p.k();)m.push(A.vo(p.gl()))
for(l=0;l<s.gi(n);++l){k=s.h(n,l)
if(!(l<m.length))return A.a(m,l)
j=m[l]
if(k!=null)o.m(0,j,this.$1(a[k]))}return o}if(a instanceof Array){i=a
o=[]
s.m(0,a,o)
h=a.length
for(s=J.l(i),l=0;l<h;++l)o.push(this.$1(s.h(i,l)))
return o}return a},
$S:41}
A.ep.prototype={
av(){return"TextAlign."+this.b}}
A.j2.prototype={
$2(a,b){var s=a.b-b.b
if(s>0)return 1
else if(s<0)return-1
return 0},
$S:98}
A.co.prototype={}
A.qZ.prototype={
lb(a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=this,a=b.at
if(a===$){s=b.r
s===$&&A.e()
r=A.x1(s)
b.at!==$&&A.bb()
b.at=r
a=r}s=b.a
s=new A.jy(a,a0/s.x*2-1,1-a1/s.y*2)
q=s.$1(-1)
p=q.a
o=q.b
n=q.c
m=s.$1(1)
l=m.a-p
k=m.b-o
j=m.c-n
i=Math.sqrt(l*l+k*k+j*j)
l/=i
k/=i
j/=i
s=b.w
s===$&&A.e()
h=s[0]
g=s[1]
f=s[2]
e=h*l+g*k+f*j
d=e*e-(h*h+g*g+f*f-1)
if(d<0)return null
c=-e-Math.sqrt(d)
if(c<0)return null
s=Math.asin(B.b.E(g+k*c,-1,1))
return new A.d_((Math.atan2(h+l*c,f+j*c)*180/3.141592653589793+180)/360,A.qR(s*180/3.141592653589793))},
hU(a1,a2,a3){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this,b=A.b([],t.f9),a=c.a,a0=c.w
a0===$&&A.e()
s=a0[0]
r=a0[1]
q=a0[2]
a0=a.cx
a0===$&&A.e()
p=c.f
p===$&&A.e()
o=Math.max(0.5,Math.cos(a.w/2))
n=A.b([],t.h)
for(m=a.x,l=a.y,k=0;k<=4;++k)for(j=l*k/4,i=0;i<=4;++i){h=c.lb(m*i/4,j)
if(h!=null)n.push(h)}g=new Float64Array(5)
f=new Float64Array(5)
e=new Float64Array(5)
d=new Float64Array(5)
m=c.r
m===$&&A.e()
l=c.x
l===$&&A.e()
new A.jw(c,s,r,q,l,m,g,f,e,d,n,a.d+a3,a0/p,o,a1,a2,b).$3(0,0,0)
B.c.au(b,new A.jv())
return b},
iH(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=B.a.aq(1,a),e=new Float64Array(33),d=new Float64Array(33)
for(s=0;s<=32;++s){r=(b+s/32)/f*2*3.141592653589793+3.141592653589793
e[s]=Math.sin(r)
d[s]=Math.cos(r)}for(q=0;q<=32;++q){p=Math.exp(3.141592653589793-(c+q/32)/f*2*3.141592653589793)
o=p*p
n=o+1
m=(o-1)/n
l=2*p/n
for(n=this.x,s=0;s<=32;++s){o=e[s]
k=d[s]
n===$&&A.e()
j=n.length
if(0>=j)return A.a(n,0)
i=n[0]
if(1>=j)return A.a(n,1)
h=n[1]
if(2>=j)return A.a(n,2)
g=n[2]
if(3>=j)return A.a(n,3)
if(i*(o*l)+h*m+g*(k*l)+n[3]>=0)return!0}}return!1}}
A.jy.prototype={
$1(a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=this.a,a0=a.length
if(0>=a0)return A.a(a,0)
s=a[0]
r=this.b
if(4>=a0)return A.a(a,4)
q=a[4]
p=this.c
if(8>=a0)return A.a(a,8)
o=a[8]
if(12>=a0)return A.a(a,12)
n=a[12]
m=a[1]
l=a[5]
k=a[9]
if(13>=a0)return A.a(a,13)
j=a[13]
i=a[2]
h=a[6]
g=a[10]
if(14>=a0)return A.a(a,14)
f=a[14]
e=a[3]
d=a[7]
c=a[11]
if(15>=a0)return A.a(a,15)
b=e*r+d*p+c*a1+a[15]
return new A.Q((s*r+q*p+o*a1+n)/b,(m*r+l*p+k*a1+j)/b,(i*r+h*p+g*a1+f)/b)},
$S:64}
A.jw.prototype={
$3(a4,a5,a6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1=this,a2={},a3=B.a.aq(1,a4)
a2.a=!1
a2.b=a2.c=1/0
a2.d=-1/0
a2.e=1/0
a2.f=-1/0
s=a1.a
r=new A.jx(a2,s,a1.b,a1.c,a1.d,a1.e,a1.f)
for(q=a1.r,p=q.$flags|0,o=a1.w,n=o.$flags|0,m=0;m<=4;++m){l=(a5+m/4)/a3*2*3.141592653589793+3.141592653589793
k=Math.sin(l)
p&2&&A.q(q)
q[m]=k
k=Math.cos(l)
n&2&&A.q(o)
o[m]=k}for(p=a1.x,n=p.$flags|0,k=a1.y,j=k.$flags|0,i=0;i<=4;++i){h=Math.exp(3.141592653589793-(a6+i/4)/a3*2*3.141592653589793)
g=h*h
f=g+1
n&2&&A.q(p)
p[i]=(g-1)/f
j&2&&A.q(k)
k[i]=2*h/f}for(i=0;i<=4;++i)for(m=0;m<=4;++m){n=q[m]
j=k[i]
r.$3(n*j,p[i],o[m]*j)}if(a6===0)r.$3(0,1,0)
if(a6===a3-1)r.$3(0,-1,0)
e=!1
if(a2.a)if(a2.d>=0){q=s.a
q=a2.b<=q.x&&a2.f>=0&&a2.e<=q.y
e=q}if(!e)for(q=a1.z,p=q.length,d=0;d<p;++d){c=q[d]
b=c.a*a3-a5
a=c.b*a3-a6
if(b>=0&&b<=1&&a>=0&&a<=1){a2.a=!0
a2.b=a2.e=0
q=s.a
a2.d=q.x
a2.f=q.y
break}}if(a4>2){if(!a2.a)return
if(!(a2.d<0)){q=s.a
q=a2.b>q.x||a2.f<0||a2.e>q.y}else q=!0
if(q)return}a0=Math.max(0,B.b.J(a1.Q+Math.log(a1.as/Math.max(a2.c,1e-9)/a1.at)/0.6931471805599453))
q=a1.ax
if(a4<q)q=a4>=Math.min(a0,q)&&a4>=a1.ay
else q=!0
if(q){if(a4<=2&&!a2.a&&!s.iH(a4,a5,a6))return
q=a2.c
s=s.f
s===$&&A.e()
a1.ch.push(new A.eQ([q*s,Math.max(a4,a0),a5,a6,a4]))
return}for(s=a4+1,q=a5*2,p=a6*2,i=0;i<2;++i)for(o=p+i,m=0;m<2;++m)a1.$3(s,q+m,o)},
$S:28}
A.jx.prototype={
$3(a,b,c){var s,r,q,p,o,n,m,l,k=this,j=a-k.c,i=b-k.d,h=c-k.e,g=Math.sqrt(j*j+i*i+h*h),f=k.a
if(g<f.c)f.c=g
s=k.f
r=s.length
if(0>=r)return A.a(s,0)
q=s[0]
if(1>=r)return A.a(s,1)
p=s[1]
if(2>=r)return A.a(s,2)
o=s[2]
if(3>=r)return A.a(s,3)
if(q*a+p*b+o*c+s[3]<0)return
s=k.r
n=s[3]*a+s[7]*b+s[11]*c+s[15]
r=k.b.a
m=((s[0]*a+s[4]*b+s[8]*c+s[12])/n+1)/2*r.x
l=(1-(s[1]*a+s[5]*b+s[9]*c+s[13])/n)/2*r.y
f.a=!0
if(m<f.b)f.b=m
if(m>f.d)f.d=m
if(l<f.e)f.e=l
if(l>f.f)f.f=l},
$S:75}
A.jv.prototype={
$2(a,b){return B.b.a1(a.a[0],b.a[0])},
$S:38}
A.hm.prototype={
cc(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i=this,h=A.b([i.dg(b,c),i.dg(b,d),i.dg(b,e)],t.b)
for(s=1/0,r=-1/0,q=0;q<3;++q){p=h[q]
if(0>=p.length)return A.a(p,0)
o=p[0]
s=Math.min(s,o)
r=Math.max(r,o)}for(o=i.b,n=B.b.J(s/o)+1,m=h;l=n*o,l<r;++n,m=j){k=i.f4(m,0,l)
j=k.b
i.eZ(k.a)
if(j.length<3)return}i.eZ(m)},
dg(a,b){var s,r,q,p,o,n=A.b([],t.n)
for(s=this.a,r=b*s,q=a.length,p=0;p<s;++p){o=r+p
if(!(o<q))return A.a(a,o)
n.push(a[o])}return n},
eZ(a){var s,r,q,p,o,n,m,l,k,j,i=this
if(a.length<3)return
if(B.c.aa(a,A.BR())){i.cS(a)
return}for(s=a.length,r=1/0,q=-1/0,p=0;p<s;++p){o=a[p]
if(1>=o.length)return A.a(o,1)
n=o[1]
r=Math.min(r,n)
q=Math.max(q,n)}for(s=i.b,m=B.b.J(r/s)+1,l=a;n=m*s,n<q;++m,l=j){k=i.f4(l,1,n)
j=k.b
i.cS(k.a)
if(j.length<3)return}i.cS(l)},
f4(a,b,c){var s,r,q,p,o,n,m,l=t.b,k=A.b([],l),j=A.b([],l),i=a.length
for(s=0;s<i;){l=a.length
if(!(s<l))return A.a(a,s)
r=a[s];++s
q=s%i
if(!(q<l))return A.a(a,q)
p=a[q]
l=r.length
if(1>=l)return A.a(r,1)
q=r[1]
if(q<-32767.5||q>32766.5){k.push(r)
j.push(r)
continue}if(!(b<l))return A.a(r,b)
o=r[b]
if(!(b<p.length))return A.a(p,b)
n=p[b]
if(o<=c)k.push(r)
if(o>=c)j.push(r)
if(1>=p.length)return A.a(p,1)
l=p[1]
if(l<-32767.5||l>32766.5)continue
if(!(o<c&&n>c))l=o>c&&n<c
else l=!0
if(l){m=this.hX(r,p,b,c)
k.push(m)
j.push(m)}}return new A.f(k,j)},
hX(a,b,c,d){var s,r,q,p,o,n,m,l,k=a.length
if(0>=k)return A.a(a,0)
s=a[0]
r=b.length
if(0>=r)return A.a(b,0)
q=b[0]
if(!(s>q))if(s===q){if(1>=k)return A.a(a,1)
k=a[1]
if(1>=r)return A.a(b,1)
k=k>b[1]
p=k}else p=!1
else p=!0
o=p?b:a
n=p?a:b
if(!(c<o.length))return A.a(o,c)
k=o[c]
if(!(c<n.length))return A.a(n,c)
m=(d-k)/(n[c]-k)
k=A.b([],t.n)
for(s=this.a,l=0;l<s;++l){if(l===c)r=d
else{if(!(l<o.length))return A.a(o,l)
r=o[l]
if(!(l<n.length))return A.a(n,l)
r+=(n[l]-r)*m}k.push(r)}return k},
cS(a){var s,r,q,p,o,n=a.length
if(n<3)return
s=this.c
r=B.a.O(s.length,this.a)
for(q=0;q<a.length;a.length===n||(0,A.i)(a),++q)B.c.v(s,a[q])
for(n=this.d,p=1;o=p+1,o<a.length;p=o){n.push(r)
s=r+p
n.push(s)
n.push(s+1)}}}
A.pZ.prototype={
$2(a,b){var s,r,q,p,o,n,m
if(a===b)return
s=Math.min(a,b)
r=Math.max(a,b)
for(q=this.a,p=B.b.J(s/q)+1,o=this.b,n=b-a;m=p*q,m<r;++p)o.push((m-a)/n)},
$S:25}
A.fJ.prototype={
G(a,b){var s=this
if(b==null)return!1
return b instanceof A.fJ&&b.a===s.a&&b.b===s.b&&b.c===s.c&&b.d===s.d},
gR(a){var s=this
return A.ej(s.a,s.b,s.c,s.d,B.e,B.e,B.e)},
p(a){var s=this
return"EdgeInsets2("+B.b.D(s.a)+", "+B.b.D(s.b)+", "+B.b.D(s.c)+", "+B.b.D(s.d)+")"}}
A.kv.prototype={
gfZ(){var s,r=this,q=r.k3
if(q===$){s=new A.kA(r).$0()
r.k3!==$&&A.bb()
r.k3=s
q=s}return q},
gfD(){var s,r,q,p,o,n,m=this,l=m.cx
l===$&&A.e()
s=m.dy
s===$&&A.e()
r=l*s
s=m.fx
s===$&&A.e()
q=m.db
q===$&&A.e()
p=m.fy
p===$&&A.e()
o=m.cy
o===$&&A.e()
n=m.dx
n===$&&A.e()
return new A.ic(l*n,s-q*r,p+o*r)},
cb(a,b){var s,r,q,p,o,n,m=this,l=m.dx
l===$&&A.e()
s=m.fr
s===$&&A.e()
r=l+b*s
if(r<=1e-9)return null
q=b/r
p=a*(1-s*q)
l=m.fx
l===$&&A.e()
s=m.cy
s===$&&A.e()
o=m.db
o===$&&A.e()
n=m.fy
n===$&&A.e()
return new A.d_(l+s*p-o*q,n+o*p+s*q)},
gd5(){var s,r,q=this,p=q.p2
if(p===$){s=q.CW
s===$&&A.e()
r=3.141592653589793*(1-2*q.c)
r=Math.cos(Math.atan((Math.exp(r)-Math.exp(-r))/2))
q.p2!==$&&A.bb()
p=q.p2=s/(40030228.88407185*r)}return p},
gdR(){var s,r,q=this,p=q.p3
if(p===$){s=q.cx
s===$&&A.e()
r=Math.max(s/2,s+0*q.gd5()/Math.cos(Math.min(q.f,89.25)*3.141592653589793/180))
q.p3!==$&&A.bb()
q.p3=r
p=r}return p},
gfE(){var s,r=this,q=r.p4
if(q===$){s=new A.ky(r).$0()
r.p4!==$&&A.bb()
r.p4=s
q=s}return q},
h7(b0,b1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6=this,a7=b0>0,a8=a7?-b0:a6.gfZ().a[3],a9=a6.R8
if(a9===$){if(a6.f===0)s=-1/0
else{r=a6.id
r===$&&A.e()
q=a6.cx
q===$&&A.e()
p=a6.dx
p===$&&A.e()
o=a6.dy
o===$&&A.e()
s=r+q*p/o*(q/a6.gfE()-1)}a6.R8!==$&&A.bb()
a9=a6.R8=s}n=Math.max(a8,a9)
a8=a6.gfZ().a
m=a8[1]
l=a8[2]
k=a8[0]
a8=a6.go
a8===$&&A.e()
r=m-a8
q=a6.id
q===$&&A.e()
p=n-q
o=a6.cb(r,p)
o.toString
a8=l-a8
p=a6.cb(a8,p)
p.toString
q=k-q
a8=a6.cb(a8,q)
a8.toString
q=a6.cb(r,q)
q.toString
r=t.h
j=A.b([o,p,a8,q],r)
i=a6.gfD()
h=i.b
g=i.c
f=i.a
e=A.b([],r)
r=a6.gd5()
d=0*r
if(a7&&d>0){c=(f+d)/f
for(b=0;b<4;++b){a=j[b]
a0=a.a-h
a1=a.b-g
a2=Math.sqrt(a0*a0+a1*a1)
a3=Math.max(a2,a6.gfE())
a4=a2*c>a3?a3/a2:c
e.push(new A.d_(h+a0*a4,g+a1*a4))}}a5=Math.max(b1,0)*r
if(a5>0){a4=Math.max(0,(f-a5)/f)
for(b=0;b<4;++b){a=j[b]
e.push(new A.d_(h+(a.a-h)*a4,g+(a.b-g)*a4))}}if(e.length===0)a7=j
else{a7=A.T(j,t.aM)
B.c.v(a7,e)
a7=A.xm(a7)}return a7},
jY(a,b,c,d){var s,r,q,p,o,n,m,l,k=this,j=k.ch
if(j===$)j=k.ch=null
if(j!=null){s=j.ax
r=new A.Q(b,0,0)
q=s.h(0,r)
if(q==null){q=j.hU(b,0,0)
s.m(0,r,q)
s=q}else s=q
return s}s=k.gfD()
if(d||k.f>60){r=k.w
q=k.cx
q===$&&A.e()
p=2*(8.314/(Math.log(Math.cos(1.557706357404939-r)/Math.cos(1.557706357404939))/0.6931471805599453)-1)
o=new A.nC(r,q,p)
n=r/2;--p
r=A.uz(p,0,n)
m=k.f*3.141592653589793/180
l=Math.min(1.557706357404939,m+n)
o.d=Math.log(Math.max(1,A.uz(p,Math.min(l,m-n),l)/(2*r)/3))/0.6931471805599453/2}else o=null
r=k.h7(a,c)
q=k.d+0
return k.jB(r,o==null?new A.n6(B.b.J(q),Math.min(B.b.J(q),b)):new A.nL(o,q,s.a,b,0))},
jB(a,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this,b=a.length
b=new A.mX(new Float64Array(b*5))
b.hl(a)
s=A.b([],t.f9)
r=c.CW
r===$&&A.e()
q=c.fx
q===$&&A.e()
p=c.db
p===$&&A.e()
o=c.cx
o===$&&A.e()
n=c.dy
n===$&&A.e()
m=c.fy
m===$&&A.e()
l=c.cy
l===$&&A.e()
k=c.dx
k===$&&A.e()
j=new A.mC(r,q-p*o*n,m+l*o*n,o*k,b,a0,s)
for(b=a.length,i=1/0,h=-1/0,g=0;g<b;++g){q=a[g].a/r
i=Math.min(i,q)
h=Math.max(h,q)}f=Math.max(B.b.J(i),-4)
e=Math.min(B.b.J(h),4)
for(d=f;d<=e;++d)j.bH(0,d,0)
B.c.au(s,A.BZ())
return s}}
A.kA.prototype={
$0(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=this.a
if(d.r===0)return new A.eP([d.y,0,d.x,0])
for(s=d.x,r=d.y,r=[B.au,new A.f(s,0),new A.f(s,r),new A.f(0,r)],s=r.length,q=d.go,p=d.id,o=d.k1,d=d.k2,n=1/0,m=1/0,l=-1/0,k=-1/0,j=0;j<s;++j){i=r[j]
q===$&&A.e()
h=i.a-q
p===$&&A.e()
g=i.b-p
o===$&&A.e()
d===$&&A.e()
f=h*o-g*d+q
e=h*d+g*o+p
n=Math.min(n,f)
m=Math.min(m,e)
l=Math.max(l,f)
k=Math.max(k,e)}return new A.eP([k,n,l,m])},
$S:86}
A.ky.prototype={
$0(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=this.a,d=e.f,c=Math.min(d,89.25)*3.141592653589793/180,b=e.cx
b===$&&A.e()
s=e.id
s===$&&A.e()
r=e.y
q=s-r/2
p=e.gd5()
o=d*3.141592653589793/180
n=Math.cos(o)
m=Math.min(Math.min(0,0),n*b/p+0-100)
l=m<0?e.gdR()-m*p/Math.cos(c):e.gdR()
o=new A.kz(l,1.5707963267948966+o)
k=e.r*3.141592653589793/180
n=Math.cos(k)
j=Math.sin(k)
i=e.a
if(i===$){d=Math.min(Math.tan((90-d)*3.141592653589793/180)*0.85,Math.tan((89.25-d)*3.141592653589793/180))
e.a!==$&&A.bb()
i=e.a=s-b*d}h=s-i
g=Math.atan(h/b)
f=g>0.01308996938995747?2*g*(0.5+q/(h*2)):0.01308996938995747
d=Math.sin(c)
r=o.$1(e.w*(Math.abs(n)*r+Math.abs(j)*e.x)/r*(0.5+q/r))
o=o.$1(f)
return(d*Math.min(A.rJ(r),A.rJ(o))+l)*1.01},
$S:37}
A.kz.prototype={
$1(a){return Math.sin(a)*this.a/Math.sin(B.b.E(3.141592653589793-this.b-a,0.01,3.1315926535897933))},
$S:3}
A.kw.prototype={
$2(a,b){var s=a.a,r=b.a
return s!==r?B.b.a1(s,r):B.b.a1(a.b,b.b)},
$S:99}
A.kx.prototype={
$3(a,b,c){var s=a.a,r=a.b
return(b.a-s)*(c.b-r)-(b.b-r)*(c.a-s)},
$S:113}
A.n6.prototype={
fQ(a,b,c){return a>=this.b?Math.max(a,this.a):-1}}
A.nL.prototype={
fQ(a,b,c){var s,r,q,p,o=this,n=o.a,m=o.c
c=Math.sqrt(b*b+m*m)
s=Math.atan(b/m)
m=Math.log(n.b/c/Math.max(0.5,Math.cos(n.a/2)))
r=Math.log(Math.cos(s))
q=n.d
q===$&&A.e()
p=B.b.J(o.b+m/0.6931471805599453+n.c*(r/0.6931471805599453)/2-q)
if(a<o.d)n=a>=o.e&&a>=p
else n=!0
return n?Math.max(a,p):-1}}
A.mC.prototype={
bH(a,b,c){var s,r,q,p,o,n,m,l,k,j=this,i=j.a/B.a.aq(1,a),h=b*i,g=c*i,f=h+i,e=g+i
if(!j.e.kD(h,g,f,e))return
s=j.b
if(s<h)r=h-s
else r=s>f?f-s:0
s=j.c
if(s<g)q=g-s
else q=s>e?e-s:0
p=Math.sqrt(r*r+q*q)
s=j.d
o=Math.sqrt(p*p+s*s)
n=j.f.fQ(a,p,o)
if(n===-2)return
if(n!==-1){j.r.push(new A.eQ([o,n,b,c,a]))
return}s=a+1
m=b*2
l=c*2
j.bH(s,m,l)
k=m+1
j.bH(s,k,l);++l
j.bH(s,m,l)
j.bH(s,k,l)}}
A.nC.prototype={}
A.mX.prototype={
hl(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this,b=a.length
for(s=0;s<b;++s){r=a[s]
q=r.a
c.b=Math.min(c.b,q)
c.c=Math.max(c.c,q)
q=r.b
c.d=Math.min(c.d,q)
c.e=Math.max(c.e,q)}for(q=c.a,p=q.$flags|0,o=0;o<b;o=m){n=a[o]
m=o+1
l=a[m%b]
k=n.b
j=l.b-k
i=n.a
h=i-l.a
for(g=0,s=0;s<b;++s){r=a[s]
f=(r.a-i)*j+(r.b-k)*h
if(Math.abs(f)>Math.abs(g))g=f}e=o*5
p&2&&A.q(q)
d=q.length
if(!(e<d))return A.a(q,e)
q[e]=i
i=e+1
if(!(i<d))return A.a(q,i)
q[i]=k
k=e+2
if(!(k<d))return A.a(q,k)
q[k]=j
k=e+3
if(!(k<d))return A.a(q,k)
q[k]=h
e+=4
if(!(e<d))return A.a(q,e)
q[e]=g}},
kD(a,b,c,d){var s,r,q,p,o,n,m,l,k,j,i,h,g=this
if(g.c<a||g.b>c||g.e<b||g.d>d)return!1
s=g.a
for(r=s.length,q=0;q<r;q+=5){p=s[q]
o=q+1
if(!(o<r))return A.a(s,o)
n=s[o]
o=q+2
if(!(o<r))return A.a(s,o)
m=s[o]
o=q+3
if(!(o<r))return A.a(s,o)
l=s[o]
o=q+4
if(!(o<r))return A.a(s,o)
k=s[o]
o=(a-p)*m
j=(b-n)*l
i=!1
if((o+j)*k<0){h=(c-p)*m
if((h+j)*k<0){j=(d-n)*l
o=(h+j)*k<0&&(o+j)*k<0}else o=i}else o=i
if(o)return!1}return!0}}
A.kL.prototype={
gi(a){var s=this.d
s=s==null?null:s.length
if(s==null){s=this.c
s=s==null?null:s.length}return s==null?this.b.length/2|0:s},
kO(a){var s,r,q,p,o,n,m,l,k,j=A.u(t.N,t.X)
for(s=this.f,r=s.a,q=J.l(r),p=this.r,o=p.a,n=J.l(o),p=p.$ti.y[1],s=s.$ti.y[1],m=0;m<q.gi(r);++m){l=p.a(n.h(o,m))
k=J.l(l)
if(a<k.gi(l)&&k.h(l,a)!=null)j.m(0,s.a(q.h(r,m)),k.h(l,a))}s=this.e
s=s==null?null:J.F(s,a)
j.m(0,"$id",s==null?a:s)
return j},
kJ(a){var s,r,q,p,o,n,m,l,k=this,j=k.c
if(j==null){s=a*2
return A.b([A.aH(k.b,s,s+2)],t.w)}r=k.d
s=r==null
if(s)q=a
else if(a===0)q=0
else{p=a-1
if(!(p>=0&&p<r.length))return A.a(r,p)
p=r[p]
q=p}if(s)o=a+1
else{if(!(a<r.length))return A.a(r,a)
o=r[a]}s=A.b([],t.w)
for(p=j.length,n=k.b,m=q;m<o;++m){if(m===0)l=0
else{l=m-1
if(!(l>=0&&l<p))return A.a(j,l)
l=j[l]*2}if(!(m>=0&&m<p))return A.a(j,m)
s.push(A.aH(n,l,j[m]*2))}return s}}
A.qB.prototype={
$1(a){},
$S:45}
A.qC.prototype={
$1(a){},
$S:12}
A.eu.prototype={
G(a,b){var s,r=this
if(b==null)return!1
s=!1
if(b instanceof A.eu)if(b.a==r.a)if(b.b==r.b)if(b.c===r.c)s=A.Bg(b.d,r.d)
return s},
gR(a){var s=this
return A.ej(s.a,s.b,s.c,A.xC(s.d.ga6().aY(0,new A.mk(),t.X)),2,null,B.e)}}
A.mk.prototype={
$1(a){return new A.f(a.a,a.b)},
$S:125}
A.bw.prototype={
cq(a){var s=this.a
return s===200?this.b:A.Z(A.tD(s,a))}}
A.e1.prototype={
p(a){return"HTTP "+this.a+" for "+this.b}}
A.fu.prototype={
ae(){var s,r,q
if(this.a)return
this.a=!0
for(s=this.b,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)s[q].$0()
B.c.S(s)}}
A.dK.prototype={
p(a){return"Cancelled"}}
A.eh.prototype={
aE(a,b,c,d){return this.h5(a,b,c,d)},
h4(a,b,c){return this.aE(a,b,c,B.aK)},
dN(a,b,c){return this.aE(a,b,null,c)},
cz(a,b){return this.aE(a,b,null,B.aK)},
h5(a,a0,a1,a2){var s=0,r=A.O(t.mk),q,p=2,o=[],n=[],m,l,k,j,i,h,g,f,e,d,c,b
var $async$aE=A.P(function(a3,a4){if(a3===1){o.push(a4)
s=p}for(;;)switch(s){case 0:e={}
d=a1==null
c=d?null:a1.a
if(c===!0)throw A.h(B.a2)
c=v.G
m=new c.Headers()
e.a=!0
a0.Y(0,new A.kG(e,m))
l=new c.AbortController()
e.b=!1
k=A.hx(a2,new A.kH(e,l))
if(!d){h=new A.kI(l)
if(a1.a)h.$0()
else a1.b.push(h)}p=4
s=e.a?7:9
break
case 7:s=10
return A.B(A.o4(a,a2),$async$aE)
case 10:s=8
break
case 9:a4=null
case 8:g=a4
s=g==null?11:13
break
case 11:s=14
return A.B(A.fd(c.fetch(a,{headers:m,signal:l.signal}),t.m),$async$aE)
case 14:s=12
break
case 13:a4=g
case 12:j=a4
s=15
return A.B(A.fd(j.arrayBuffer(),t.a),$async$aE)
case 15:i=a4
c=j.status
h=A.r6(i,0,null)
q=new A.bw(c,h)
n=[1]
s=5
break
n.push(6)
s=5
break
case 4:p=3
b=o.pop()
if(e.b){e=A.y8("No answer from "+a,a2)
throw A.h(e)}e=d?null:a1.a
if(e===!0)throw A.h(B.a2)
throw b
n.push(6)
s=5
break
case 3:n=[2]
case 5:p=2
k.ae()
s=n.pop()
break
case 6:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$aE,r)}}
A.kG.prototype={
$2(a,b){if(B.eX.t(0,a.toLowerCase()))return
this.b.append(a,b)
this.a.a=!1},
$S:52}
A.kH.prototype={
$0(){this.a.b=!0
this.b.abort()},
$S:0}
A.kI.prototype={
$0(){return this.a.abort()},
$S:0}
A.jg.prototype={
kQ(a,b){return A.Z(A.ay("A browser cannot read the file "+this.a))}}
A.ec.prototype={}
A.oq.prototype={
$1(a){return a===this.a},
$S:57}
A.hi.prototype={
kV(a){var s,r=this,q=r.r,p=r.a
p=q?p:A.BJ(p,r.b,r.c,r.e,r.d,r.f)
if(a==null)return new A.f(A.Bs(p),null)
s=A.BE(p,r.b,r.c,a)
return new A.f(s,q?null:p)}}
A.qI.prototype={
$2(a,b){var s,r,q,p,o=a.length
if(!(b>=0&&b<o))return A.a(a,b)
s=a[b]
r=b+1
if(!(r<o))return A.a(a,r)
q=a[r]
r=b+2
if(!(r<o))return A.a(a,r)
p=a[r]
return this.a?s*256+q+p/256-32768:-1e4+(s*65536+q*256+p)*0.1},
$S:60}
A.qJ.prototype={
$1(a){return B.b.M(B.b.E(a/8+0.5019607843137255,0,1)*255)},
$S:23}
A.qH.prototype={
$1(a){return(a/255*8-4.015686274509804)/this.a},
$S:4}
A.la.prototype={
aG(a,b,c,d){var s,r,q,p,o,n,m
for(s=this.f,r=b*10+c,q=s.length,p=a.$flags|0,o=0;o<4;++o){n=a[o]
m=r+o
if(!(m<q))return A.a(s,m)
m=s[m]
p&2&&A.q(a)
a[o]=n+m*d}},
ha(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h=this
B.n.a7(c,0,4,0)
switch(h.a){case 1:s=h.b
r=a*s*2
q=b*s*2
p=B.b.E(Math.acos(B.b.E(h.eB(0,r,q),-1,1)),0,1.5707963267948966)
o=Math.atan(Math.sqrt(r*r+q*q))*4/3.141592653589793/3.141592653589793
h.aG(c,0,2,p*o)
h.aG(c,0,6,(1.5707963267948966-p)*o)
break
case 2:s=h.b
r=a*s*2
q=b*s*2
n=A.u8(r,q)
s=h.f
if(0>=s.length)return A.a(s,0)
s=s[0]
m=Math.atan(Math.sqrt(r*r+q*q))*2/3.141592653589793
s=(n+(s+3.141592653589793))/3.141592653589793+0.5
l=1-Math.abs(s-2*Math.floor(s/2)-1)
h.aG(c,0,2,m*l)
h.aG(c,0,6,m*(1-l))
break
case 3:s=h.b
r=a*s*2
q=b*s*2
for(s=h.f.length/10|0,k=0;k<s;++k){j=B.b.E(h.eC(k,r,q,!0),0,1)
i=2*j
if(j>0.5)h.aG(c,k,6,(i-1)/s)
else h.aG(c,k,2,(1-i)/s)}break
case 4:s=h.b
j=B.b.E(h.eB(0,a*s*2,b*s*2),0,1)
s=2*j
if(j>0.5)h.aG(c,0,6,s-1)
else h.aG(c,0,2,1-s)
break
default:h.ju(a,b,c)}},
eC(a,b,c,d){var s,r,q,p,o,n,m=this.f,l=a*10,k=m.length
if(!(l<k))return A.a(m,l)
s=m[l]
r=s+(d?0:3.141592653589793);++l
if(!(l<k))return A.a(m,l)
q=m[l]
p=d?-Math.cos(r):Math.cos(r)
o=d?-Math.sin(r):Math.sin(r)
n=Math.cos(q)
return(Math.sin(q)-(c*p*n-b*o*n))/Math.sqrt(1+b*b+c*c)},
eB(a,b,c){return this.eC(a,b,c,!1)},
ju(a,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this.f,b=c.length
if(0>=b)return A.a(c,0)
s=c[0]
r=Math.atan(0.625*Math.sqrt(a*a+a0*a0))
q=A.u8(a,a0)
p=this.b
o=1.875-p*1.75
n=p!==0.5?(Math.pow(o,r)-1)/(Math.pow(o,1.5707963267948966)-1)*1.5707963267948966:r
m=B.b.E(p*2,0,1)
l=(1-Math.cos(n))*m
s=(q+(s+3.141592653589793))/3.141592653589793+0.5
k=Math.abs(s-2*Math.floor(s/2)-1)
j=Math.sin(n)*m
if(5>=b)return A.a(c,5)
s=c[5]
if(9>=b)return A.a(c,9)
for(p=this.e,i=p.length,s=1-(s+(c[9]-s)*k)*j,h=a1.$flags|0,g=0;g<4;++g){f=c[2+g]
e=6+g
if(!(e<b))return A.a(c,e)
e=c[e]
if(!(g<i))return A.a(p,g)
d=p[g]
h&2&&A.q(a1)
a1[g]=d*l*s+(f+(e-f)*k)*j}}}
A.ak.prototype={
gc_(){var s,r,q=new A.l3(),p=new A.l2(),o=this.a,n=q.$1(o),m=this.b,l=q.$1(m),k=this.c,j=q.$1(k),i=p.$1(0.2225045*n+0.7168786*l+0.0606169*j)
q=o===m
s=q&&m===k?i:p.$1((0.4360747*n+0.3850649*l+0.1430804*j)/0.96422)
r=q&&m===k?i:p.$1((0.0139322*n+0.0971045*l+0.7141733*j)/0.82521)
return new A.Q(Math.max(0,116*i-16),500*(s-i),200*(i-r))}}
A.l3.prototype={
$1(a){return a<=0.04045?a/12.92:Math.pow((a+0.055)/1.055,2.4)},
$S:3}
A.l2.prototype={
$1(a){return a>0.008856451679035631?Math.pow(a,0.3333333333333333):a/0.12841854934601665+0.13793103448275862},
$S:3}
A.l0.prototype={
$1(a){return a>0.20689655172413793?a*a*a:0.12841854934601665*(a-0.13793103448275862)},
$S:3}
A.l1.prototype={
$1(a){return B.b.E(a<=0.0031308?12.92*a:1.055*Math.pow(a,0.4166666666666667)-0.055,0,1)},
$S:3}
A.l8.prototype={
$0(){return A.xX(this.a)},
$S:72}
A.l4.prototype={
$1(a){return a+a},
$S:73}
A.l5.prototype={
$1(a){return a.length!==0},
$S:35}
A.l6.prototype={
$2(a,b){var s,r=this.a
if(!(a<r.length))return A.a(r,a)
s=r[a]
if(B.d.dt(s,"%")){r=A.a8(B.d.a5(s,0,s.length-1))
r=(r==null?0:r)/100}else{r=A.a8(s)
r=(r==null?0:r)/b}return r},
$S:78}
A.l7.prototype={
$1(a){var s,r=this
if(a<0)++a
if(a>1)--a
if(a<0.16666666666666666){s=r.a
return s+(r.b-s)*6*a}if(a<0.5)return r.b
if(a<0.6666666666666666){s=r.a
return s+(r.b-s)*(0.6666666666666666-a)*6}return r.a},
$S:3}
A.x.prototype={}
A.oE.prototype={
$1(a){return a.w==null?a.b.h(0,this.a):this.b.$1(a)},
$S:1}
A.pY.prototype={
$1(a){return this.a},
$S:1}
A.pW.prototype={
$1(a){var s,r,q=this.a.$1(a)
if(typeof q=="string"&&B.d.t(q,"{")){s=this.b
r=s.h(0,q)
if(r==null){r=A.vb(q)
s.m(0,q,r)
s=r}else s=r
return s.$1(a)}return q instanceof A.bt?q:A.iA(A.aE(q))},
$S:1}
A.pX.prototype={
$1(a){var s=this.a.$1(a)
return s instanceof A.bt?s:A.iA(A.aE(s))},
$S:84}
A.oy.prototype={
$1(a){var s,r,q,p,o,n
for(s=this.a,r=s.length,q=t.j,p=0,o="";p<s.length;s.length===r||(0,A.i)(s),++p){n=s[p]
o+=typeof n=="string"?n:A.aE(a.b.h(0,B.c.gq(q.a(n))))}return A.iA(o.charCodeAt(0)==0?o:o)},
$S:6}
A.oL.prototype={
$1(a){var s,r,q,p
A:{s=t.j.b(a)
r=null
q=!1
if(s){p=J.l(a)
if(p.gi(a)>=1)if("coalesce"===p.h(a,0)){r=p.a3(a,1)
q=J.l(r)
q=q.gK(r)&&q.a4(r,new A.oM())}}if(q){s=["$images"]
B.c.v(s,r)
break A}if(s){s=[]
for(q=J.D(a);q.k();)s.push(this.$1(q.gl()))
break A}s=a
break A}return s},
$S:41}
A.oM.prototype={
$1(a){var s
if(t.j.b(a)){s=J.l(a)
s=s.gK(a)&&J.j(s.gq(a),"image")}else s=!1
return s},
$S:13}
A.oN.prototype={
$1(a){var s,r=this.a.$1(a)
A:{if(r instanceof A.bt){s=r.p(0)
break A}s=r
break A}return s},
$S:1}
A.oJ.prototype={
$1(a){return!0},
$S:2}
A.oK.prototype={
$1(a){return J.j(this.a.$1(a),!0)},
$S:2}
A.of.prototype={
$2(a,b){return J.j(b,"$type")?a.c:a.b.h(0,b)},
$S:87}
A.o6.prototype={
$1(a){var s,r,q
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)if(!J.j(s[q].$1(a),!0))return!1
return!0},
$S:2}
A.o7.prototype={
$1(a){var s,r,q
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)if(J.j(s[q].$1(a),!0))return!0
return!1},
$S:2}
A.o8.prototype={
$1(a){var s,r,q
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)if(J.j(s[q].$1(a),!0))return!1
return!0},
$S:2}
A.o9.prototype={
$1(a){return!a.b.H(this.a)},
$S:2}
A.oa.prototype={
$1(a){return!this.a.t(0,this.b.$2(a,this.c))},
$S:2}
A.ob.prototype={
$1(a){return this.a.t(0,this.b.$2(a,this.c))},
$S:2}
A.oc.prototype={
$1(a){return J.j(this.a.$2(a,this.b),this.c)},
$S:2}
A.od.prototype={
$1(a){return!J.j(this.a.$2(a,this.b),this.c)},
$S:2}
A.oe.prototype={
$1(a){var s=this
return A.rM(A.af(s.a),s.b.$2(a,s.c),s.d)},
$S:2}
A.ql.prototype={
$1(a4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=this,a1=null,a2=A.z(a0.a.$1(a4)),a3=a2!=null
if(a3&&isNaN(a2))return a1
if(!a3||a2<=B.c.gq(a0.b))return B.c.kg(a0.c,a4)
a3=a0.b
if(a2>=B.c.gF(a3))return B.c.kx(a0.c,a4)
s=a3.length
r=1
for(;;){if(!(r<s))return A.a(a3,r)
q=a3[r]
if(!(q<a2))break;++r}s=r-1
a3=a3[s]
p=q-a3
o=a2-a3
if(p===0)n=0
else{a3=a0.d
if(a3!=null){a3=A.yX(a3,o/p)
n=a3}else{a3=a0.e
a3=a3===1?o/p:(Math.pow(a3,o)-1)/(Math.pow(a3,p)-1)
n=a3}}a3=a0.c
if(!(s<a3.length))return A.a(a3,s)
m=a3[s].$1(a4)
if(!(r<a3.length))return A.a(a3,r)
l=a3[r].$1(a4)
if(typeof m=="number"&&typeof l=="number"){if(a0.f&&m>0&&l>0)return m*Math.pow(l/m,n)
return m+(l-m)*n}a3=t.j
if(a3.b(m)&&a3.b(l)&&J.J(m)===J.J(l)){a3=A.b([],t.n)
for(s=J.l(m),q=J.l(l),k=0;k<s.gi(m);++k){j=s.h(m,k)
if(!(typeof j=="number"))if(typeof j=="string")j=A.a8(j)
else if(A.V(j))j=j?1:0
else j=a1
if(j==null)j=0
i=q.h(l,k)
if(!(typeof i=="number"))if(typeof i=="string")i=A.a8(i)
else if(A.V(i))i=i?1:0
else i=a1
if(i==null)i=0
h=s.h(m,k)
if(!(typeof h=="number"))if(typeof h=="string")h=A.a8(h)
else if(A.V(h))h=h?1:0
else h=a1
a3.push(j+(i-(h==null?0:h))*n)}return a3}g=A.aO(m)
f=A.aO(l)
if(g!=null&&f!=null){switch(a0.r){case"hcl":m=g.gc_()
l=f.gc_()
a3=m.c
s=m.b
e=Math.atan2(a3,s)
q=l.c
j=l.b
d=Math.atan2(q,j)
c=Math.sqrt(s*s+a3*a3)
b=Math.sqrt(j*j+q*q)
a=d-e
if(a>3.141592653589793)a-=6.283185307179586
e+=(a<-3.141592653589793?a+6.283185307179586:a)*n
a4=c+(b-c)*n
a3=m.a
s=Math.cos(e)
q=Math.sin(e)
j=g.d
j=A.u4(a3+(l.a-a3)*n,s*a4,q*a4,j+(f.d-j)*n)
a3=j
break
case"lab":m=g.gc_()
l=f.gc_()
a3=m.a
s=m.b
q=m.c
j=g.d
j=A.u4(a3+(l.a-a3)*n,s+(l.b-s)*n,q+(l.c-q)*n,j+(f.d-j)*n)
a3=j
break
default:a3=A.u6(g,f,n)
break}return a3}return m},
$S:1}
A.nR.prototype={
$3(a,b,c){var s=1-a,r=3*s
return r*s*a*b+r*a*a*c+a*a*a},
$S:36}
A.oi.prototype={
$1(a){return a.b.h(0,this.a)},
$S:1}
A.oj.prototype={
$1(a){return a.a},
$S:15}
A.ok.prototype={
$1(a){var s=this.a.$1(a)
return s==null?this.b:s},
$S:1}
A.ol.prototype={
$1(a){var s
if(t.j.b(a)){s=J.l(a)
s=s.gK(a)&&t.f.b(s.gq(a))}else s=!1
return s},
$S:8}
A.om.prototype={
$1(a){var s=this.a.h(0,this.b.$1(a))
return s==null?this.c:s},
$S:1}
A.on.prototype={
$1(a){var s
if(typeof a!="number"){if(t.j.b(a)){s=J.l(a)
s=s.gK(a)&&s.a4(a,new A.oh())}else s=!1
s=s||A.aO(a)!=null}else s=!0
return s},
$S:13}
A.oh.prototype={
$1(a){return typeof a=="number"},
$S:8}
A.oo.prototype={
$1(a){var s,r,q,p,o,n,m=this,l=m.a.$1(a)
if(typeof l!="number")return m.b
s=m.c
r=B.c.gq(s)
q=s.length
p=m.d
o=p.length
n=0
for(;;){if(!(n<o&&p[n]<=l))break
if(!(n<q))return A.a(s,n)
r=s[n];++n}return r},
$S:1}
A.op.prototype={
$1(a){return typeof a.b.h(0,this.a)=="number"?this.b.$1(a):this.c},
$S:1}
A.nZ.prototype={
$1(a){var s,r=this.a,q=r.length,p=a.a,o=0
for(;;){s=o+1
if(!(s<q&&r[s]<=p))break
o=s}r=this.b
if(!(o<r.length))return A.a(r,o)
return r[o].$1(a)},
$S:1}
A.o_.prototype={
$1(a){return a.a},
$S:15}
A.cT.prototype={
jW(a,b){var s,r,q,p,o,n=a.toLowerCase(),m=b.toLowerCase(),l=B.d.a1(A.ve(n),A.ve(m))
if(l===0&&this.b)l=B.d.a1(n,m)
if(l===0&&this.a){s=t.L.j("k.E")
r=A.T(new A.ap(a),s)
q=A.T(new A.ap(b),s)
p=0
for(;;){if(!(l===0&&p<r.length&&p<q.length))break
if(!(p<r.length))return A.a(r,p)
o=A.G(r[p])
s=o===o.toLowerCase()?0:1
if(!(p<q.length))return A.a(q,p)
o=A.G(q[p])
l=B.a.a1(s,o===o.toLowerCase()?0:1);++p}}if(l>0)s=1
else s=l<0?-1:l
return s}}
A.oC.prototype={
$1(a){var s=$.w4().h(0,a)
return s==null?a:s},
$S:22}
A.oR.prototype={
$1(a){var s=this.a
return a<s.length?A.t(s[a]):A.ax(null)},
$S:51}
A.oQ.prototype={
$0(){var s,r,q,p=A.b([],t.V)
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)p.push(A.t(s[q]))
return p},
$S:145}
A.pU.prototype={
$1(a){return new A.pV(this.a.$1(0),a)},
$S:146}
A.pV.prototype={
$1(a){var s=A.z(this.a.$1(a))
return s==null?null:this.b.$1(s)},
$S:17}
A.oS.prototype={
$1(a){var s,r=this.a.$1(a)
A:{if(t.f.b(r)){s=r.h(0,this.b.$1(a))
break A}s=null
break A}return s},
$S:1}
A.oT.prototype={
$1(a){return a.b.h(0,this.a)},
$S:1}
A.oU.prototype={
$1(a){return a.b.h(0,this.a.$1(a))},
$S:1}
A.p4.prototype={
$1(a){var s,r=this.a.$1(a)
A:{if(t.f.b(r)){s=r.H(this.b.$1(a))
break A}s=!1
break A}return s},
$S:2}
A.pf.prototype={
$1(a){return a.b.H(this.a)},
$S:2}
A.pq.prototype={
$1(a){return!a.b.H(this.a)},
$S:2}
A.pB.prototype={
$1(a){return a.b},
$S:53}
A.pM.prototype={
$1(a){return a.b.h(0,"$id")},
$S:1}
A.pQ.prototype={
$1(a){return a.f},
$S:1}
A.pR.prototype={
$1(a){return a.e.h(0,this.a)},
$S:1}
A.pS.prototype={
$1(a){return a.e.h(0,this.a.$1(a))},
$S:1}
A.oV.prototype={
$1(a){var s=this,r=s.a,q=r<=0?1:B.b.E((0-s.b-s.c)/r,0,1)
if(q>=1)return s.d.$1(a)
return A.uL(s.e.$1(a),s.d.$1(a),A.z9(q))},
$S:1}
A.oW.prototype={
$1(a){var s,r,q,p=A.b([],t.s)
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)p.push(A.aE(s[q].$1(a)))
return new A.aY(p,new A.oP(),t.no).aj(0,"\x1f")},
$S:6}
A.oP.prototype={
$1(a){return a.length!==0},
$S:35}
A.oX.prototype={
$1(a){var s,r,q,p=[]
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)p.push(s[q].$1(a))
return p},
$S:54}
A.oY.prototype={
$1(a){return 0},
$S:15}
A.oZ.prototype={
$1(a){var s,r,q,p,o=this.a.$1(a)
A:{s=o instanceof A.cT
r=null
if(s){r=o.c
q=r
q=typeof q=="string"}else q=!1
if(q){p=s?r:o.c
if(p==null)p=A.af(p)
q=p
break A}q="en"
break A}return q},
$S:6}
A.p_.prototype={
$1(a){var s=a.w,r=s==null?null:s.$0()
if(r!=null){s=a.c
s=s!=="Polygon"&&this.a.kn(r,s==="LineString")}else s=!1
return s},
$S:2}
A.p0.prototype={
$1(a){var s=a.w,r=s==null?null:s.$0()
return r==null?null:this.a.k5(r,a.c)},
$S:17}
A.p1.prototype={
$1(a){return A.rW(this.a.$1(a))},
$S:6}
A.p2.prototype={
$1(a){var s=A.uN(this.a.$1(a))
return s==null?null:A.b([s.a*255,s.b*255,s.c*255,s.d],t.n)},
$S:55}
A.p3.prototype={
$1(a){var s,r,q,p,o,n,m,l=this.a.$1(a),k=typeof l=="string"
if(k)s=A.T(new A.ap(l),t.L.j("k.E"))
else s=l
if(!t.j.b(s))return null
r=J.l(s)
q=r.gi(s)
p=new A.pT(q)
o=p.$2(this.b.$1(a),0)
n=this.c
m=r.I(s,o,Math.max(o,A.rJ(p.$2(n==null?null:n.$1(a),q))))
return k?A.aQ(J.bd(m,t.S),0,null):m},
$S:1}
A.pT.prototype={
$2(a,b){var s=A.z(a),r=s==null?null:B.b.D(s)
if(r==null)r=b
if(r<0)r+=this.a
return B.a.E(r,0,this.a)},
$S:56}
A.p5.prototype={
$1(a){var s,r,q,p,o=null,n=this.a.$1(a),m=this.b.$1(a),l=this.c,k=l==null,j=A.z(k?o:l.$1(a))
j=j==null?o:B.b.D(j)
if(j==null)j=0
s=Math.max(0,j)
if(typeof n=="string"){r=A.T(new A.ap(n),t.L.j("k.E"))
l=A.aQ(A.aX(r,0,A.bB(s,"count",t.S),A.a2(r).c),0,o)
if(A.V(m))k=A.r(m)
else k=m==null?"null":A.aE(m)
q=B.d.bb(n,k,l.length)
return q<0?-1:new A.ap(B.d.a5(n,0,q)).gi(0)}if(t.j.b(n)){l=A.z(k?o:l.$1(a))
p=l==null?o:B.b.D(l)
if(p==null)p=0
if(p<0)p=Math.max(0,p+J.J(n))
l=J.l(n)
return p>=l.gi(n)?-1:l.bb(n,m,p)}return-1},
$S:39}
A.p6.prototype={
$1(a){return a.a},
$S:15}
A.p7.prototype={
$1(a){return a.c},
$S:6}
A.p8.prototype={
$1(a){return!A.vK(this.a.$1(a))},
$S:2}
A.p9.prototype={
$1(a){var s,r,q=this,p=q.a.$1(a),o=q.b.$1(a),n=q.c.$1(a)
if(typeof p=="string"&&typeof o=="string"&&n instanceof A.cT){s=n.jW(p,o)
switch(q.d){case"==":r=s===0
break
case"!=":r=s!==0
break
case"<":r=s<0
break
case"<=":r=s<=0
break
case">":r=s>0
break
default:r=s>=0
break}return r}r=q.d
switch(r){case"==":r=J.j(p,o)
break
case"!=":r=!J.j(p,o)
break
default:r=A.rM(r,p,o)
break}return r},
$S:2}
A.pa.prototype={
$1(a){var s,r=J.j(this.a.$1(a),!0),q=J.j(this.b.$1(a),!0),p=this.c.$1(a)
A:{if(typeof p=="string"){s=p
break A}s=null
break A}return new A.cT(r,q,s)},
$S:58}
A.pb.prototype={
$1(a){return J.j(this.a.$1(a),this.b.$1(a))},
$S:2}
A.pc.prototype={
$1(a){return!J.j(this.a.$1(a),this.b.$1(a))},
$S:2}
A.pd.prototype={
$1(a){return A.rM(this.a,this.b.$1(a),this.c.$1(a))},
$S:2}
A.pe.prototype={
$1(a){var s,r,q,p,o,n
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].$1(a)
o=!1
if(p!=null){n=J.az(p)
if(!n.G(p,!1))if(!n.G(p,0))if(!n.G(p,""))p=!(typeof p=="number"&&isNaN(p))
else p=o
else p=o
else p=o}else p=o
if(!p)return!1}return!0},
$S:2}
A.pg.prototype={
$1(a){var s,r,q,p,o,n
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].$1(a)
o=!1
if(p!=null){n=J.az(p)
if(!n.G(p,!1))if(!n.G(p,0))if(!n.G(p,""))p=!(typeof p=="number"&&isNaN(p))
else p=o
else p=o
else p=o}else p=o
if(p)return!0}return!1},
$S:2}
A.ph.prototype={
$1(a){var s,r,q,p,o,n
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].$1(a)
o=!1
if(p!=null){n=J.az(p)
if(!n.G(p,!1))if(!n.G(p,0))if(!n.G(p,""))p=!(typeof p=="number"&&isNaN(p))
else p=o
else p=o
else p=o}else p=o
if(p)return!1}return!0},
$S:2}
A.pi.prototype={
$1(a){var s,r,q,p,o,n
for(s=this.a,r=0;q=r+1,p=s.length,q<p;r+=2){if(!(r<p))return A.a(s,r)
p=s[r].$1(a)
o=!1
if(p!=null){n=J.az(p)
if(!n.G(p,!1))if(!n.G(p,0))if(!n.G(p,""))p=!(typeof p=="number"&&isNaN(p))
else p=o
else p=o
else p=o}else p=o
if(p){if(!(q<s.length))return A.a(s,q)
return s[q].$1(a)}}return r<p?s[r].$1(a):null},
$S:1}
A.pj.prototype={
$1(a){var s=this.a.h(0,this.b.$1(a))
return(s==null?this.c:s).$1(a)},
$S:1}
A.pk.prototype={
$1(a){var s,r,q,p
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].$1(a)
if(p!=null)return p}return null},
$S:1}
A.pl.prototype={
$1(a){var s,r,q,p,o,n,m=this,l=A.z(m.a.$1(a))
if(l==null)return m.b.$1(a)
if(isNaN(l))return null
s=m.b
r=m.d
q=r.length
p=m.c
o=p.length
n=0
for(;;){if(!(n<o&&p[n]<=l))break
if(!(n<q))return A.a(r,n)
s=r[n];++n}return s.$1(a)},
$S:1}
A.pm.prototype={
$1(a){var s,r,q=this.a.$1(a)
A:{if(q instanceof A.ak){s="rgba("+B.b.M(q.a*255)+","+B.b.M(q.b*255)+","+B.b.M(q.c*255)+","+A.aE(q.d)+")"
break A}if(t.j.b(q)){s=B.p.aL(q,null)
break A}if(t.f.b(q)){s=B.p.aL(q,null)
break A}s=A.V(q)
if(s)r=A.r(q)
else r=q==null?"null":A.aE(q)
if(r==="null")s=""
else if(s)s=A.r(q)
else s=q==null?"null":A.aE(q)
break A}return s},
$S:6}
A.pn.prototype={
$1(a){var s,r,q=A.z(this.a.$1(a))
if(q==null)return""
s=A.z(this.b.$1(a))
r=s==null?null:B.b.D(s)
if(r==null)r=0
s=A.z(this.c.$1(a))
s=s==null?null:B.b.D(s)
if(s==null)s=3
return A.zh(q,r,Math.max(r,s))},
$S:6}
A.po.prototype={
$1(a){return A.b(A.aE(this.a.$1(a)).split(A.aE(this.b.$1(a))),t.s)},
$S:59}
A.pp.prototype={
$1(a){var s,r=this.a.$1(a)
A:{if(t.j.b(r)){s=J.iF(r,A.AK(),t.N).aj(0,A.aE(this.b.$1(a)))
break A}s=""
break A}return s},
$S:6}
A.pr.prototype={
$1(a){var s,r,q,p,o=A.b([],t.n)
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].$1(a)
if(!(typeof p=="number"))if(typeof p=="string")p=A.a8(p)
else if(A.V(p))p=p?1:0
else p=null
o.push(p==null?0:p)}if(o.length<3)return null
s=B.b.N(o[0],360)
r=B.b.E(o[1]/100,0,1)
if(2>=o.length)return A.a(o,2)
p=B.b.E(o[2]/100,0,1)
o=o.length>3?o[3]:1
return A.u5(s/360,r,p,o)},
$S:32}
A.ps.prototype={
$1(a){var s,r,q,p,o,n
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].$1(a)
if(p!=null)o=typeof p=="string"&&B.d.bF(p).length===0
else o=!0
if(o)return 0
if(typeof p=="number")n=p
else if(typeof p=="string"){o=A.a8(p)
n=o}else{if(A.V(p))o=p?1:0
else o=null
n=o}if(n!=null&&!isNaN(n))return n}return null},
$S:17}
A.pt.prototype={
$1(a){var s,r,q,p,o,n,m
for(s=this.a,r=s.length,q=t.f,p=this.b,o=0;o<s.length;s.length===r||(0,A.i)(s),++o){n=s[o].$1(a)
switch(p){case"number":m=typeof n=="number"
break
case"string":m=typeof n=="string"
break
case"boolean":m=A.V(n)
break
default:m=q.b(n)
break}if(m)return n}return null},
$S:1}
A.pu.prototype={
$1(a){return A.vK(this.a.$1(a))},
$S:2}
A.pv.prototype={
$1(a){var s,r,q,p
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=A.uN(s[q].$1(a))
if(p!=null)return p}return null},
$S:32}
A.pw.prototype={
$1(a){var s,r=this.a.$1(a)
if(!t.j.b(r))return null
s=this.b
if(s!=null&&J.J(r)!==s)return null
s=this.c
if(s!=null&&s!=="value"&&!J.t1(r,new A.oO(s)))return null
return r},
$S:61}
A.oO.prototype={
$1(a){return A.rW(a)===this.a},
$S:8}
A.px.prototype={
$1(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=null,c=A.b([],t.eJ)
for(s=this.a,r=s.length,q=t.j,p=t.s,o=0;o<s.length;s.length===r||(0,A.i)(s),++o){n=s[o]
m=n.a
l=n.b
k=n.c
n=k?"":A.aE(m.$1(a))
j=k?A.aE(m.$1(a)):d
i=l.h(0,"font-scale")
i=i==null?d:i.$1(a)
if(!(typeof i=="number"))if(typeof i=="string")i=A.a8(i)
else if(A.V(i))i=i?1:0
else i=d
if(i==null)i=1
h=l.h(0,"text-font")
g=h==null?d:h.$1(a)
A:{if(q.b(g)){h=A.b([],p)
for(f=J.D(g);f.k();)h.push(A.r(f.gl()))
break A}h=d
break A}f=l.h(0,"text-color")
f=A.aO(f==null?d:f.$1(a))
e=l.h(0,"vertical-align")
c.push(new A.c9(j,n,i,h,f,A.dA(e==null?d:e.$1(a))))}return new A.bt(c)},
$S:62}
A.py.prototype={
$1(a){var s,r,q,p
for(s=this.a,r=s.length,q=0,p="";q<s.length;s.length===r||(0,A.i)(s),++q)p+=A.aE(s[q].$1(a))
return p.charCodeAt(0)==0?p:p},
$S:6}
A.pz.prototype={
$1(a){return A.aE(this.a.$1(a)).toUpperCase()},
$S:6}
A.pA.prototype={
$1(a){return A.aE(this.a.$1(a)).toLowerCase()},
$S:6}
A.pC.prototype={
$1(a){var s,r,q,p,o,n,m=this.a
A:{s=this.b
r=s.length
if(r!==0){q=null
break A}if("+"===m){q=0
break A}if("*"===m){q=1
break A}if("min"===m){q=1/0
break A}q=-1/0
break A}for(p=q,o=0;o<s.length;s.length===r||(0,A.i)(s),++o){n=s[o].$1(a)
if(!(typeof n=="number"))if(typeof n=="string"){q=A.a8(n)
n=q}else{if(A.V(n))q=n?1:0
else q=null
n=q}if(n==null)return null
if(p==null)p=n
else{switch(m){case"+":q=p+n
break
case"*":q=p*n
break
case"min":q=Math.min(p,n)
break
default:q=Math.max(p,n)
break}p=q}}return p},
$S:17}
A.pD.prototype={
$1(a){return-a},
$S:3}
A.pE.prototype={
$1(a){var s,r=A.z(this.a.$1(a)),q=A.z(this.b.$1(a))
if(r==null||q==null)return null
switch(this.c){case"-":s=r-q
break
case"/":s=r/q
break
case"%":s=B.b.N(r,q)
break
default:s=Math.pow(r,q)
break}return s},
$S:17}
A.pF.prototype={
$1(a){return B.b.P(a)},
$S:3}
A.pG.prototype={
$1(a){return Math.floor(a)},
$S:3}
A.pH.prototype={
$1(a){return Math.ceil(a)},
$S:3}
A.pI.prototype={
$1(a){return Math.abs(a)},
$S:3}
A.pJ.prototype={
$1(a){return Math.log(a)/2.302585092994046},
$S:3}
A.pK.prototype={
$1(a){return Math.log(a)/0.6931471805599453},
$S:3}
A.pL.prototype={
$1(a){var s,r=this.a.$1(a)
if(typeof r=="string")s=new A.ap(r).gi(0)
else s=t.j.b(r)?J.J(r):null
return s},
$S:63}
A.pN.prototype={
$1(a){var s,r=this.a.$1(a),q=this.b.$1(a)
if(t.j.b(r))return J.t0(r,q)
if(typeof r=="string"){if(q!=null){if(A.V(q))s=A.r(q)
else s=A.aE(q)
s=B.d.t(r,s)&&r.length!==0}else s=!1
return s}return!1},
$S:2}
A.pO.prototype={
$1(a){var s=this.a.$1(a),r=A.z(this.b.$1(a)),q=r==null?null:B.b.D(r)
return t.j.b(s)&&q!=null&&q>=0&&q<J.J(s)?J.F(s,q):null},
$S:40}
A.pP.prototype={
$1(a){var s,r,q,p,o,n=A.b([],t.n)
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].$1(a)
if(!(typeof p=="number"))if(typeof p=="string")p=A.a8(p)
else if(A.V(p))p=p?1:0
else p=null
n.push(p==null?0:p)}s=n.length
if(s<3)return null
r=n[0]
p=n[1]
o=n[2]
n=s>3?n[3]:1
return new A.ak(r/255,p/255,o/255,n)},
$S:32}
A.nX.prototype={
$1(a){return typeof a=="number"},
$S:8}
A.nY.prototype={
$1(a){return a<0||a>255},
$S:21}
A.c9.prototype={}
A.bt.prototype={
p(a){var s=this.a
return new A.aT(s,new A.jk(),A.a2(s).j("aT<1,o>")).cp(0)}}
A.jk.prototype={
$1(a){return a.b},
$S:66}
A.qo.prototype={
$1(a){return a.c===1&&a.d==null&&a.e==null&&a.f==null&&a.a==null},
$S:67}
A.qQ.prototype={
$1(a){return a.length===0},
$S:35}
A.kq.prototype={}
A.ks.prototype={
$1$1(a,b){this.a.a=!1
return a},
$1(a){return this.$1$1(a,t.z)},
$S:68}
A.kr.prototype={
$1(a){var s,r,q,p,o,n,m,l,k=this.a.h(0,a)
A:{s=null
r=!1
q=null
p=null
o=!1
if(t.j.b(k)){n=J.l(k)
if(n.gi(k)===3){m=n.h(k,0)
if(typeof m=="number"){A.a1(m)
l=n.h(k,1)
r=typeof l=="number"
if(r){A.a1(l)
s=n.h(k,2)
o=typeof s=="number"
p=l}q=m}}}if(o){o=A.b([q,p,A.a1(r?s:J.F(k,2))],t.n)
break A}o=this.b.$1$1(B.bS,t.B)
break A}return o},
$S:69}
A.kt.prototype={
$1(a){var s,r=this.a.h(0,a)
A:{if(typeof r=="number"){s=r
break A}s=this.b.$1$1(0,t.i)
break A}return s},
$S:70}
A.ku.prototype={
$1(a){var s,r,q,p,o,n,m=this.a.h(0,a)
A:{s=null
r=null
q=!1
if(t.j.b(m)){p=J.l(m)
if(p.gi(m)===2){o=p.h(m,0)
if(typeof o=="number"){A.a1(o)
n=p.h(m,1)
if(typeof n=="number"){A.a1(n)
q=o<n
r=n}s=o}}}if(q){q=new A.f(s,r)
break A}q=this.b.$1$1(B.b1,t.aL)
break A}return q},
$S:71}
A.hc.prototype={
d6(a){var s,r,q,p,o,n,m,l,k,j=this
if(!t.f.b(a))return
s=a.h(0,"coordinates")
switch(a.h(0,"type")){case"FeatureCollection":r=a.h(0,"features")
if(t.j.b(r))J.qT(r,j.geO())
break
case"Feature":j.d6(a.h(0,"geometry"))
break
case"GeometryCollection":q=a.h(0,"geometries")
if(t.j.b(q))J.qT(q,j.geO())
break
case"Point":B.c.v(j.a,A.kN([s]))
break
case"MultiPoint":B.c.v(j.a,A.kN(s))
break
case"LineString":j.b.push(A.kN(s))
break
case"MultiLineString":if(t.j.b(s))B.c.v(j.b,J.iF(s,A.rV(),t.B))
break
case"Polygon":if(t.j.b(s)){p=J.iF(s,A.rV(),t.B)
p=A.T(p,p.$ti.j("a0.E"))
j.c.push(p)}break
case"MultiPolygon":p=t.j
if(p.b(s))for(o=J.D(s),n=j.c,m=t.B;o.k();){l=o.gl()
if(p.b(l)){k=J.iF(l,A.rV(),m)
k=A.T(k,k.$ti.j("a0.E"))
n.push(k)}}break}},
kn(a,b){var s,r,q,p,o,n,m=this,l=J.S(a)
if(l.a4(a,new A.kQ())||m.c.length===0)return!1
for(s=l.gn(a);s.k();){r=s.gl()
for(q=J.l(r),p=0;p<q.gi(r);p+=2){o=q.h(r,p)
n=q.h(r,p+1)
if(!(m.df(o,n)||m.df(o+360,n)||m.df(o-360,n)))return!1}}if(!b)return!0
for(l=l.gn(a);l.k();)if(!m.hI(l.gl()))return!1
return!0},
hI(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f
for(s=J.l(a),r=this.c,q=0;p=q+3,p<s.gi(a);q=m)for(o=r.length,n=q+1,m=q+2,l=0;l<r.length;r.length===o||(0,A.i)(r),++l)for(k=B.c.gn(r[l]);k.k();){j=k.gl()
for(i=J.l(j),h=0;g=h+3,g<i.gi(j);h=f){f=h+2
if(A.xE(s.h(a,q),s.h(a,n),s.h(a,m),s.h(a,p),i.h(j,h),i.h(j,h+1),i.h(j,f),i.h(j,g)))return!1}}return!0},
df(a,b){var s,r,q,p,o,n,m,l,k
for(s=this.c,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q)for(p=B.c.gn(s[q]);p.k();){o=p.gl()
for(n=J.l(o),m=0;l=m+3,l<n.gi(o);m=k){k=m+2
if(A.hd(a,b,n.h(o,m),n.h(o,m+1),n.h(o,k),n.h(o,l))===0)return!1}}return this.eu(a,b)},
eu(a,b){var s,r,q,p,o
for(s=this.c,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){for(p=B.c.gn(s[q]),o=!1;p.k();)if(A.tV(a,b,p.gl()))o=!o
if(o)return!0}return!1},
k5(a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=this,a=t.n,a0=A.b([],a)
for(s=J.S(a1),r=s.gn(a1);r.k();)B.c.v(a0,r.gl())
r=a0.length
if(r===0)return 1/0
if(1>=r)return A.a(a0,1)
q=Math.cos(a0[1]*3.141592653589793/180)
p=1/(1-0.0066943799901413165*(1-q*q))
r=Math.sqrt(p)
o=111319.49079327358*Math.sqrt(p)*p*0.9933056200098587
n=111319.49079327358*r*q/o
if(a2==="Point"){r=A.b([],t.b)
for(m=0;l=a0.length,m<l;m+=2){k=a0[m]
j=m+1
if(!(j<l))return A.a(a0,j)
r.push(A.b([k,a0[j]],a))}i=r}else i=a1
r=A.b([],t.b)
for(l=b.a,h=0;k=l.length,h<k;h+=2){j=l[h]
g=h+1
if(!(g<k))return A.a(l,g)
r.push(A.b([j,l[g]],a))}B.c.v(r,b.b)
for(a=b.c,l=a.length,f=0;f<a.length;a.length===l||(0,A.i)(a),++f)B.c.v(r,a[f])
for(m=0;a=a0.length,m<a;m+=2){l=a0[m]
k=m+1
if(!(k<a))return A.a(a0,k)
if(b.eu(l,a0[k]))return 0}if(a2==="Polygon")for(a=r.length,f=0;f<r.length;r.length===a||(0,A.i)(r),++f){e=r[f]
for(a0=J.l(e),m=0;m+1<a0.gi(e);m+=2)if((s.dJ(a1,new A.kP(e,m)).gi(0)&1)===1)return 0}for(a=J.D(i),d=1/0;a.k();){a0=a.gl()
for(s=r.length,f=0;f<r.length;r.length===s||(0,A.i)(r),++f){c=A.xD(a0,r[f],n)
if(c<d)d=c}}return d*o}}
A.kQ.prototype={
$1(a){return J.d4(a)},
$S:30}
A.kM.prototype={
$6(a,b,c,d,e,f){return(c-a)*(f-b)-(d-b)*(e-a)},
$S:31}
A.kP.prototype={
$1(a){var s=this.a,r=this.b,q=J.l(s)
return A.tV(q.h(s,r),q.h(s,r+1),a)},
$S:30}
A.kO.prototype={
$6(a,b,c,d,e,f){return(c-a)*(f-b)-(d-b)*(e-a)},
$S:31}
A.bv.prototype={}
A.fV.prototype={}
A.hw.prototype={}
A.hb.prototype={}
A.fU.prototype={}
A.dP.prototype={
p(a){var s=this
return A.r(s.a)+","+A.r(s.b)+","+A.r(s.c)+","+A.r(s.d)}}
A.fA.prototype={}
A.ho.prototype={}
A.ll.prototype={
ft(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2=this,b3=null,b4="url",b5="attribution",b6=b2.a,b7=b6.h(0,"layers"),b8=t.j
b7=J.D(b8.b(b7)?b7:B.a8)
s=t.f
r=b2.y
q=b2.r
p=q.c
o=b2.x
n=b2.w
m=b2.z
while(b7.k()){l=b7.gl()
if(!s.b(l))continue
k=A.xg(l)
if(J.j(k.e.h(0,"visibility"),"none"))continue
j=k.b
if(A.ya(j)){i=p.length
h=b2.jG(k)
if(h!=null)q.A(0,h)
if(J.j(j,"symbol")){b2.Q=p.length
b2.as=new A.f(o.length,n.length)}g=k.d.h(0,A.r(j)+"-layer-opacity")
if(g!=null){f=A.t(g)
for(e=i;e<p.length;++e)m.m(0,e,f)}}else{d=J.az(j)
if(d.G(j,"background")){c=k.d
b=c.h(0,"background-pattern")
r.push(new A.f(p.length,new A.cP(-1,o.length,-1,0)))
A.R(c.h(0,"background-color"),"#000000")
A.R(c.h(0,"background-opacity"),1)
if(b!=null)A.it(b)
o.push(new A.fp())}else if(d.G(j,"raster")||d.G(j,"hillshade")||d.G(j,"color-relief"))b2.hv(k)}}a=b2.jl()
a0=b6.h(0,"sprite")
b7=b2.jA()
if(b6.h(0,"sky")!=null){a1=b6.h(0,"sky")
a1=s.b(a1)?a1:B.b_
r=a1.h(0,"sky-color")
A.t(r==null?"#88C6FC":r)
r=a1.h(0,"horizon-color")
A.t(r==null?"#ffffff":r)
r=a1.h(0,"sky-horizon-blend")
A.t(r==null?0.8:r)
r=a1.h(0,"fog-color")
A.t(r==null?"#ffffff":r)
r=a1.h(0,"fog-ground-blend")
A.t(r==null?0.5:r)
r=a1.h(0,"horizon-fog-blend")
A.t(r==null?0.8:r)
r=a1.h(0,"atmosphere-blend")
A.t(r==null?0.8:r)}r=A.ud(b6.h(0,"projection"))
o=A.wV(b6.h(0,"light"))
n=A.xl(b6.h(0,"metadata"))
b2.iu(a)
A:{m=typeof a0=="string"
if(m)break A
a2=b3
a3=b3
a4=!1
j=!1
if(b8.b(a0)){d=J.l(a0)
a5=d.gi(a0)>=1
if(a5){a2=d.h(a0,0)
a4=s.b(a2)
if(a4){t.F.a(a2)
a3=a2.h(0,b4)
d=a3
if(d==null){t.F.a(a2)
d=a2.H(b4)}else d=!0
if(d)j=typeof a3=="string"}}}else a5=!1
if(j){if(a4)j=a3
else{j=a5?a2:J.F(a0,0)
a3=t.F.a(j).h(0,b4)
j=a3}A.af(j)
break A}break A}j=A.b([],t.m_)
if(m)j.push(new A.f("",a0))
if(b8.b(a0))for(b8=J.D(a0);b8.k();){a6=b8.gl()
a7=b3
a8=!1
a9=b3
m=!1
if(s.b(a6)){b0=a6.h(0,"id")
if(b0==null)d=a6.H("id")
else d=!0
if(d){a8=typeof b0=="string"
if(a8){a7=a6.h(0,b4)
if(a7==null)d=a6.H(b4)
else d=!0
if(d)m=typeof a7=="string"
a9=b0}}}if(m){b1=A.af(a8?a7:a6.h(0,b4))
j.push(new A.f(a9==="default"?"":A.r(a9)+":",b1))}}b6=b6.h(0,"glyphs")
b6=typeof b6=="string"?b6:b3
b8=A.aN(t.N)
for(m=b2.d.gaD(),m=m.gn(m);m.k();){a6=m.gl()
if(s.b(a6)&&typeof a6.h(0,b5)=="string")b8.A(0,A.af(a6.h(0,b5)))}A.T(b8,b8.$ti.c)
return new A.lr(q.e,b7,n,o,r,q.b,p,q.d,b2.e,b2.c,j,b6)},
jG(a){var s,r,q,p=a.c,o=this.jt(p.h(0,"source"))
if(o==null)return null
s=p.h(0,"source-layer")
r=typeof s=="string"
if(!r){q=this.e
if(o>>>0!==o||o>=q.length)return A.a(q,o)
q=!(q[o] instanceof A.bJ)}else q=!1
if(q)return null
r=r?s:""
return new A.ma(a,o,r,p.h(0,"filter"))},
jt(a){return this.f.be(a,new A.lo(this,a))},
hv(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=this,e=null,d=a.d,c=f.d.h(0,a.c.h(0,"source"))
if(!t.f.b(c))return
s=d.gZ()
if(s.aa(s,B.b4.gfv(B.b4))){A.R(d.h(0,"raster-hue-rotate"),0)
A.R(d.h(0,"raster-saturation"),0)
A.R(d.h(0,"raster-contrast"),0)
A.R(d.h(0,"raster-brightness-min"),0)
A.R(d.h(0,"raster-brightness-max"),1)}J.j(d.h(0,"raster-resampling"),"nearest")
s=d.h(0,"resampling")
if(s!=null)A.t(s)
A.R(d.h(0,"raster-opacity"),1)
r=c.h(0,"url")
r=typeof r=="string"?r:e
q=A.qO(c.h(0,"tiles"))
p=A.z(c.h(0,"tileSize"))
if(p==null)p=512
o=A.iv(c.h(0,"maxzoom"))
n=a.b
m=c.h(0,"type")
A:{l="raster"===n
s=l
if(s){s="image"===m
k=m
j=!0}else{k=e
j=!1
s=!1}i=e
if(s){B:{if(A.Ax(c.h(0,"coordinates"))!=null)s=r!=null
else s=!1
if(s){s=new A.fV()
break B}s=i
break B}break A}if(l){if(j)s=k
else{s=m
k=s
j=!0}s="raster"===s}else s=!1
if(s){A.eq(c)
s=A.z(d.h(0,"raster-fade-duration"))
B.b.E(s==null?300:s,0,1/0)
s=new A.hb()
break A}h="hillshade"===n
g=e
if(h){if(j)s=k
else{s=m
k=s
j=!0}g="raster-dem"===s
s=g}else s=!1
if(s){A.t(1)
A.eq(c)
J.j(c.h(0,"encoding"),"terrarium")
A.R(d.h(0,"hillshade-exaggeration"),0.5)
A.t("#000000")
A.t("#ffffff")
A.vj(d.h(0,"hillshade-shadow-color"),"#000000")
A.vj(d.h(0,"hillshade-highlight-color"),"#ffffff")
s=d.h(0,"hillshade-accent-color")
if(s!=null)A.t(s)
s=d.h(0,"hillshade-method")
A.r(s==null?"standard":s)
A.vA(d.h(0,"hillshade-illumination-direction"),335)
A.vA(d.h(0,"hillshade-illumination-altitude"),45)
J.j(d.h(0,"hillshade-illumination-anchor"),"map")
s=new A.fU()
break A}if("color-relief"===n)if(h)s=g
else{g="raster-dem"===(j?k:m)
s=g}else s=!1
if(s){s=f.hM(a,c,o,r,p,q)
break A}s=i
break A}if(s==null)return
i=f.w
f.y.push(new A.f(f.r.c.length,new A.cP(i.length,-1,-1,0)))
i.push(s)},
hM(a,b,c,d,e,a0){var s,r,q,p,o,n,m,l=a.d,k=t.n,j=A.b([],k),i=A.b([],k),h=l.h(0,"color-relief-color"),g=t.j,f=!1
if(g.b(h)){s=J.l(h)
if(s.gi(h)>=3)if("interpolate"===s.h(h,0)){r=s.h(h,2)
if(g.b(r)){t.W.a(r)
g=J.l(r)
if(g.gi(r)===1)g="elevation"===g.h(r,0)
else g=f}else g=f}else g=f
else g=f}else g=f
if(g){q=J.wo(h,3)
p=new A.x(B.f,B.f)
for(o=0;g=o+1,f=q.length,g<f;o+=2){if(!(o<f))return A.a(q,o)
n=q[o]
if(!(typeof n=="number"))if(typeof n=="string"){f=A.a8(n)
n=f}else{if(A.V(n))f=n?1:0
else f=null
n=f}if(n==null)continue
if(!(g<q.length))return A.a(q,g)
m=A.aO(A.t(q[g]).$1(p))
if(m==null)m=B.eS
j.push(n)
g=m.d
B.c.v(i,A.b([m.a*g,m.b*g,m.c*g,g],k))}}if(j.length===0){j.push(0)
B.c.v(i,A.b([0,0,0,0],k))}if(j.length<2){j.push(B.c.gq(j)+1)
B.c.v(i,B.c.I(i,0,4))}A.R(l.h(0,"color-relief-opacity"),1)
A.eq(b)
A.wE(b)
new Float64Array(A.N(j))
new Float64Array(A.N(i))
A.R(l.h(0,"resampling"),"linear")
return new A.fA()},
iu(a){var s,r,q,p,o,n,m,l,k=this.as
if(k==null)return a.length
s=k.a
r=k.b
for(q=a.length,p=this.Q,o=0;o<q;++o){n=a[o]
m=!0
if(!(n.c>=0&&n.d>=p)){l=n.b
if(!(l>=0&&l>=s)){m=n.a
m=m>=0&&m>=r}}if(m)return o}return q},
jA(){var s,r=this.a.h(0,"terrain"),q=t.f
if(!q.b(r))return null
s=this.d.h(0,r.h(0,"source"))
if(!q.b(s)||!J.j(s.h(0,"type"),"raster-dem"))return null
A.t(1)
s.h(0,"url")
A.qO(s.h(0,"tiles"))
A.z(s.h(0,"tileSize"))
A.iv(s.h(0,"maxzoom"))
A.eq(s)
J.j(s.h(0,"encoding"),"terrarium")
A.z(r.h(0,"exaggeration"))
return new A.ho()},
jl(){var s,r,q,p,o,n,m,l,k,j,i,h=this,g={},f=h.r.c,e=A.b([],t.in)
g.a=0
s=new A.ln(h,f)
r=new A.lm(g,e,s)
for(q=h.y,p=h.z,o=0,n=0;n<=f.length;++n){for(;;){m=q.length
if(o<m){if(!(o>=0))return A.a(q,o)
m=q[o].a===n}else m=!1
if(!m)break
r.$1(n)
l=o+1
if(!(o>=0&&o<q.length))return A.a(q,o)
e.push(q[o].b)
o=l}m=!0
if(n!==f.length)if(n>g.a){if(J.j(s.$1(n),s.$1(g.a)))if(n!==h.Q){if(!(n<f.length))return A.a(f,n)
k=f[n].gbN()
j=g.a
if(!(j<f.length))return A.a(f,j)
if(k===f[j].gbN()){k=f.length
if(!(n<k))return A.a(f,n)
if(!(f[n] instanceof A.cA)){j=g.a
if(!(j<k))return A.a(f,j)
if(!(f[j] instanceof A.cA)){if(p.H(n)||p.H(g.a)){k=f.length
if(!(n<k))return A.a(f,n)
j=f[n]
i=n-1
if(!(i<k))return A.a(f,i)
i=j.a!==f[i].a
k=i}else k=!1
if(!k){k=f.length
if(!(n<k))return A.a(f,n)
j=f[n]
if(!(j instanceof A.br&&j.dx)){m=g.a
if(!(m<k))return A.a(f,m)
m=f[m]
m=m instanceof A.br&&m.dx}}}}}}}else m=!1
if(m)r.$1(n)}return e}}
A.lo.prototype={
$0(){var s,r,q,p,o,n,m,l,k,j,i,h,g=null,f="promoteId",e="generateId",d="encoding",c=this.a,b=this.b,a=c.d.h(0,b)
if(!t.f.b(a))return g
s=J.j(a.h(0,"type"),"geojson")
if(!s&&!J.j(a.h(0,"type"),"vector"))return g
r=A.qO(a.h(0,"tiles"))
q=a.h(0,"data")
p=A.iv(a.h(0,"maxzoom"))
if(s&&J.j(a.h(0,"cluster"),!0)){o=A.z(a.h(0,"clusterRadius"))
if(o==null)o=g
if(o==null)o=50
n=A.iv(a.h(0,"clusterMaxZoom"))
if(n==null)n=(p==null?18:p)-1
n=B.a.E(n,0,24)
m=A.iv(a.h(0,"clusterMinPoints"))
if(m==null)m=2
l=a.h(0,"clusterProperties")
A:{if(t.F.b(l)){k=A.u(t.N,t.X)
for(j=l.ga6(),j=j.gn(j);j.k();){i=j.gl()
k.m(0,A.r(i.a),i.b)}break A}k=B.f
break A}h=new A.j_(o,n,m,k)}else h=g
c=c.e
if(s){A.r(b)
b=a.h(0,f)
o=J.j(a.h(0,e),!0)
n=a.h(0,"filter")
m=A.z(a.h(0,"buffer"))
if(m==null)m=g
A.r(typeof q=="string"?q:A.dG(q))
if(h!=null)B.p.aL(h.d,g)
A.r(a.h(0,f))
A.r(a.h(0,e))
A.c5(a.h(0,"filter"))
A.r(a.h(0,"buffer"))
b=new A.bJ(m,n,h,o,p,b)}else{A.r(b)
b=a.h(0,"url")
b=typeof b=="string"?b:g
o=a.h(0,f)
n=A.eq(a)
m=J.j(a.h(0,d),"mlt")
A.r(a.h(0,"url"))
A.r(a.h(0,f))
k=A.eq(a).b
if(k!=null)B.c.aj(k,",")
A.r(a.h(0,d))
b=new A.cj(b,r,n,m,p,o)}c.push(b)
return c.length-1},
$S:74}
A.ln.prototype={
$1(a){var s=this.a.r.b,r=this.b
if(!(a<r.length))return A.a(r,a)
r=r[a].b
if(!(r>=0&&r<s.length))return A.a(s,r)
return s[r].c},
$S:22}
A.lm.prototype={
$1(a){var s=this.a,r=s.a
if(a>r)this.b.push(new A.cP(-1,-1,this.c.$1(r),s.a))
s.a=a},
$S:16}
A.dV.prototype={}
A.jf.prototype={
cA(a,b,c,d){return c?B.b.E((d+Math.max(0,a))*Math.sqrt(Math.max(0,b)/150),0.7+0.28*(1-this.a),1):1}}
A.fN.prototype={}
A.mb.prototype={
A(a,b){var s,r=this
switch(b.a.b){case"symbol":s=r.jy(b)
break
case"heatmap":s=r.iq(b)
break
case"circle":s=r.hH(b)
break
case"line":s=r.iA(b)
break
default:s=r.ic(b)
break}return s},
jy(f4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2=this,c3=null,c4="text-font",c5="text-offset",c6="text-rotation-alignment",c7="viewport",c8="icon-rotation-alignment",c9="text-anchor",d0="icon-offset",d1="text-size",d2="icon-size",d3="symbol-height-offset",d4="symbol-sort-key",d5="text-transform",d6="lowercase",d7="text-letter-spacing",d8="text-max-width",d9="text-justify",e0="text-rotate",e1="vertical",e2="icon-padding",e3="icon-text-fit",e4=f4.a,e5=f4.b,e6=f4.c,e7=f4.d,e8=e4.d,e9=e4.e,f0=e9.h(0,"text-field"),f1=e9.h(0,"icon-image"),f2=f0!=null&&!J.j(f0,""),f3=f1!=null&&!J.j(f1,"")
if(!f2&&!f3)return
s=c2.a
if(f2&&s!=null&&B.d.t(A.c5(f0),"name")){r=A.b(["coalesce"],t.G)
for(q=s.$ti,p=new A.ad(s,s.gi(0),q.j("ad<y.E>")),o=t.s,q=q.j("y.E");p.k();){n=p.d
r.push(A.b(["get",n==null?q.a(n):n],o))}f0=r}r=e9.h(0,c4)
m=A.c5(r==null?"":r).toLowerCase()
A.rU(e9.h(0,c5))
l=e9.h(0,"symbol-placement")
if(l==null)l="point"
k=A.z(e9.h(0,"symbol-spacing"))
if(k==null)k=250
j=J.j(e9.h(0,c6),c7)
i=J.j(e9.h(0,c8),c7)
e9.h(0,c9)
A.Ah(e9.h(0,"text-variable-anchor-offset"),e9.h(0,"text-variable-anchor"))
h=e9.h(0,"icon-anchor")
A.rU(e9.h(0,d0))
r=t.N
g=A.aN(r)
for(f=0;f<10;++f)A.c4(e8.h(0,B.ce[f]),g)
A.c4(e9.h(0,d1),g)
A.c4(e9.h(0,d2),g)
A.c4(e9.h(0,d0),g)
A.c4(e9.h(0,c5),g)
A.c4(e9.h(0,d3),g)
for(f=0;f<8;++f)A.c4(e9.h(0,B.c3[f]),g)
e=new A.mj(e9)
q=f2?f0:c3
p=f3?f1:c3
o=e4.f
n=e4.r
d=e9.h(0,d4)
c=e9.h(0,"icon-rotate")
if(c==null)c=0
b=A.T(g,g.$ti.c)
B.c.bj(b)
a=A.y5(A.h4(["source",e5,"sourceLayer",e6,"filter",e7,"text",q,"icon",p,"placement",l,"spacing",k,"textUpright",j,"iconUpright",i,"minZoom",o,"maxZoom",n,"sortKey",d,"iconRotate",c,"paintKeys",b],r,t.X))
q=A.R(e9.h(0,d1),16)
A.R(e8.h(0,"text-color"),"#000000")
A.R(e8.h(0,"text-opacity"),1)
A.t(e8.h(0,"text-halo-color"))
A.R(e8.h(0,"text-halo-width"),0)
p=A.AP(m)
if(!B.d.t(m,"italic"))B.d.t(m,"oblique")
d=f2?A.AO(e9.h(0,c4)):B.a7
c=J.j(e9.h(0,d5),"uppercase")
if(e.$1(d5)==null)if(J.j(e9.h(0,d5),d6))A.t(d6)
e.$1(d7)
e.$1(d8)
e.$1(d9)
e.$1(c9)
e.$1(e0)
e.$1(c4)
if(J.j(l,"point")){a0=e9.h(0,"text-writing-mode")
A:{if(t.j.b(a0)){b=A.b([],t.u)
for(a1=J.D(a0);a1.k();){a2=a1.gl()
a3=J.az(a2)
if(a3.G(a2,e1)||a3.G(a2,"horizontal"))b.push(a3.G(a2,e1))}break A}break A}}b=A.z(e9.h(0,d7))
if(b==null)b=0
a1=A.z(e9.h(0,"text-line-height"))
switch(e9.h(0,d9)){case"left":a3=B.eZ
break
case"right":a3=B.f_
break
default:a3=B.f0
break}J.j(e9.h(0,d9),"auto")
A.z(e9.h(0,"text-padding"))
J.j(e9.h(0,c6),"map")
a4=J.j(e9.h(0,c6),"viewport-glyph")
J.j(e9.h(0,c8),"map")
A.z(e9.h(0,e2))
A.BG(e9.h(0,e2))
J.j(e9.h(0,"text-ignore-placement"),!0)
switch(e9.h(0,"icon-pitch-alignment")){case"map":break
case"viewport":break
default:switch(e9.h(0,c8)){case"map":break
case"viewport":break
default:if(typeof l=="string")B.d.az(l,"line")
break}break}switch(e9.h(0,"text-pitch-alignment")){case"map":break
case"viewport":break
default:a5=e9.h(0,c6)
B:{if("map"===a5)break B
if("viewport"===a5||"viewport-glyph"===a5)break B
if(typeof l=="string")B.d.az(l,"line")
break B}break}a6=J.j(e9.h(0,"text-keep-upright"),!1)
J.j(e9.h(0,"icon-ignore-placement"),!0)
A.R(e8.h(0,"text-halo-blur"),0)
a7=A.z(e9.h(0,d8))
if(a7==null)a7=10
a8=A.R(e9.h(0,d2),1)
A.R(e8.h(0,"icon-opacity"),1)
A.R(e8.h(0,"icon-color"),"#000000")
A.z(e9.h(0,e0))
if(!A.vv(e9.h(0,c5)))A.t(e9.h(0,c5))
J.j(e9.h(0,"text-optional"),!0)
J.j(e9.h(0,"icon-optional"),!0)
A.qt(e9,"icon")
A.qt(e9,"text")
A.qt(e9,"icon")
A.qt(e9,"text")
A.AG(e9)
J.j(e9.h(0,"symbol-z-order"),"viewport-y")
e9.h(0,d4)
A.c4(e9.h(0,d2),A.aN(r))
r=e9.h(0,e3)
J.j(r==null?"none":r,"none")
e9.h(0,e3)
C:{break C}a9=e9.h(0,"icon-text-fit-padding")
D:{r=t.j
b0=c3
b1=!1
b2=!1
if(r.b(a9)){b3=J.l(a9)
if(b3.gi(a9)===4){b4=b3.h(a9,0)
if(typeof b4=="number"){A.a1(b4)
b5=b3.h(a9,1)
if(typeof b5=="number"){A.a1(b5)
b6=b3.h(a9,2)
b1=typeof b6=="number"
if(b1){A.a1(b6)
b0=b3.h(a9,3)
b2=typeof b0=="number"}}}}}if(b2){A.a1(b1?b0:J.F(a9,3))
break D}break D}A.z(e9.h(0,"text-radial-offset"))
if(r.b(h)||t.f.b(h))A.t(h)
if(!A.vv(e9.h(0,d0)))A.t(e9.h(0,d0))
r=e8.h(0,"text-translate")
if(r!=null)A.t(r)
J.j(e8.h(0,"text-translate-anchor"),c7)
r=e8.h(0,"icon-halo-color")
if(r!=null)A.t(r)
r=e8.h(0,"icon-halo-width")
if(r!=null)A.t(r)
r=e8.h(0,"icon-translate")
if(r!=null)A.t(r)
r=e8.h(0,"icon-halo-blur")
if(r!=null)A.t(r)
J.j(e8.h(0,"icon-translate-anchor"),c7)
b7=e9.h(0,d3)
E:{if(b7==null||0===b7)break E
A.t(b7)
break E}J.j(e9.h(0,"symbol-height-anchor"),"absolute")
b8=e4.c.h(0,"metadata")
F:{if(t.f.b(b8)){J.j(b8.h(0,"vmap:hidden-by-buildings"),!0)
break F}break F}b9=A.z(e9.h(0,"text-max-angle"))
G:{r=c3
if(b9!=null){r=b9*3.141592653589793/180
break G}break G}c0=new A.cQ(e4.a,a,q,p,d,c,b,a1,a3,a4,!a6,a7,a8,r)
r=c2.d
r.push(c0)
c1=c2.w.be(A.c5([e5,e6,e7,o,n,e9]),new A.mi(c0))
if(c1!==c0){q=c1.c
c0.c=c1.c=q===0?r.length:q}r=c2.f
q=A.c5(A.b(["s",a.a],t.s))
r.a+=q},
iq(a){var s,r,q,p=a.a,o=p.d
A.R(o.h(0,"heatmap-radius"),30)
p.gbh()
J.j(o.h(0,A.r(p.b)+"-translate-anchor"),"viewport")
s=this.cK(a,B.M,A.iz(o,B.ca))
A.t("#ffffff")
A.R(o.h(0,"heatmap-opacity"),1)
r=A.R(o.h(0,"heatmap-weight"),1)
q=A.R(o.h(0,"heatmap-intensity"),1)
A.x7(o.h(0,"heatmap-color"),q,r)
this.c.push(new A.cA(p.a,s,p.f,p.r))},
hH(a){var s,r,q,p,o,n="viewport",m="circle-blur",l=a.a,k=l.d,j=A.iz(k,B.cC),i=A.R(k.h(0,"circle-radius"),5),h=k.h(0,"circle-stroke-width")
l.gbh()
J.j(k.h(0,A.r(l.b)+"-translate-anchor"),n)
s=this.cK(a,B.M,j)
A.R(k.h(0,"circle-color"),"#000000")
A.R(k.h(0,"circle-opacity"),1)
if(h==null)r=null
else{A.R(k.h(0,"circle-stroke-color"),"#000000")
r=A.t(h)
A.R(k.h(0,"circle-stroke-opacity"),1)
r=new A.iX(r)}q=J.j(k.h(0,"circle-pitch-alignment"),"map")
p=J.j(k.h(0,"circle-pitch-scale"),n)
o=k.h(0,m)==null?null:A.t(k.h(0,m))
this.c.push(new A.bF(new A.md(i),r,q,!p,o,l.a,s,l.f,l.r))},
iA(b6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4="line-gradient",a5=null,a6="line-cap",a7=b6.a,a8=a7.d,a9=a7.e,b0=A.iz(a8,B.c9),b1=a8.h(0,"line-offset"),b2=a8.h(0,"line-blur"),b3=a8.h(0,a4)!=null&&b1!=null?a5:a8.h(0,"line-dasharray"),b4=A.AA(b3),b5=b4.length===0&&A.q2(b3)==null?A.Az(b3):B.ar
if(b4.length!==0)s=B.c.gq(b4).b
else s=b5.length!==0?B.c.gq(b5):A.q2(b3)
r=A.R(a8.h(0,"line-width"),1)
q=a8.h(0,"line-gap-width")
p=q==null?a5:A.t(q)
o=p!=null?new A.mg(r,p):r
n=a8.h(0,"line-pattern")
m=n==null
l=m?a8.h(0,a4):a5
k=this.f
j=!m
i=l==null
h=!i
g=A.c5(A.b(["l",j,h],t.G))
k.a+=g
f=b2!=null&&m&&i
k=a7.gbh()
g=J.j(a8.h(0,A.r(a7.b)+"-translate-anchor"),"viewport")
if(j)j=B.H
else switch(a9.h(0,a6)){case"round":j=B.an
break
case"square":j=B.ao
break
default:j=B.H
break}e=s==null
d=!e||!m||f||h
e=f&&e
c=b1==null
switch(a9.h(0,"line-join")){case"round":b=B.aN
break
case"bevel":b=B.ap
break
default:b=B.T
break}h=this.hE(b6,B.F,b0,j,d,e,b,h,!c)
j=m&&i?A.R(a8.h(0,"line-color"),"#000000"):A.t("#ffffff")
i=i?a5:A.t(l)
if(t.j.b(l)){e=J.l(l)
e=e.gK(l)&&J.j(e.gq(l),"step")}else e=!1
d=A.R(a8.h(0,"line-opacity"),1)
c=c?a5:A.t(b1)
b=f?A.t(b2):a5
a=m?s:a5
a0=m?b4:B.a9
a1=m?b5:B.ar
a2=m&&b5.length!==0?A.t(b3):a5
switch(a9.h(0,a6)){case"round":a3=B.bj
break
case"square":a3=B.bk
break
default:a3=B.aI
break}m=m?a5:A.it(n)
this.c.push(A.tO(b,h,j,a,a3,a1,a2,a0,p,i,e,a7.a,a7.r,a7.f,c,d,!1,m,b0.a!==0,k,g,o))},
ic(a7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=this,d=null,c="#000000",b="-translate-anchor",a="viewport",a0="fill-antialias",a1="fill-outline-color",a2=a7.a,a3=a2.d,a4=A.af(a2.b),a5=a4+"-color",a6=a3.h(0,a5)
if(a6==null)a6=c
s=a4+"-opacity"
r=a3.h(0,s)
if(r==null)r=1
q=a4+"-pattern"
p=A.iz(a3,A.b([a5,s,q],t.s))
o=a3.h(0,q)
q=e.f
s=o==null
a5=A.c5(A.b(["f",!s],t.G))
q.a+=a5
a5=e.c
q=a2.a
a2.gbh()
J.j(a3.h(0,a4+b),a)
n=e.cK(a7,B.a1,p)
m=a2.f
l=a2.r
if(s)A.R(a6,c)
else A.t("#ffffff")
A.t(r)
k=s?d:A.it(o)
if(!s)A.R(a6,c)
j=!1
if(a4==="fill")if(!J.j(a3.h(0,a0),!1))j=!s||a3.h(0,a1)==null
if(j)j=s?A.R(a6,c):A.t("#ffffff")
else j=d
i=a4==="fill-extrusion"
a5.push(new A.br(k,j,i,q,n,m,l))
if(i){h=e.f1(A.c5(["extrusion",a7.b,a7.c,a7.d,a3.h(0,"fill-extrusion-height"),a3.h(0,"fill-extrusion-base"),a6,a3.h(0,"fill-extrusion-vertical-gradient"),a2.e.h(0,"fill-extrusion-rounded-corner-distance"),o]),a2,new A.me(a7,a3,o,a6,a2))
A.t(r)
a2.gbh()
J.j(a3.h(0,a4+b),a)
e.e.push(new A.fN(h))}g=a3.h(0,a1)
if(g==null||!s||J.j(a3.h(0,a0),!1))return
f=A.iz(a3,B.cw)
s=a2.gbh()
n=J.j(a3.h(0,a4+b),a)
a5.push(A.tO(d,e.hD(a7,B.F,f,!0),A.t(g),d,B.aI,B.ar,d,B.a9,d,d,!1,q,l,m,d,A.t(r),!0,d,f.a!==0,s,n,new A.mf()))},
cJ(a,b,c,d,a0,a1,a2,a3,a4,a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=null,e={}
e.a=e.b=e.c=null
s=a.a
r=a.b
e.c=r
q=a.c
e.b=q
p=a.d
e.a=p
o=b===B.F
n=o?s.e.h(0,"line-join"):f
m=o?s.e.h(0,"line-cap"):f
l=t.j
k=l.b(m)||t.f.b(m)?m:f
j=o?s.e.h(0,"line-miter-limit"):f
i=o?s.e.h(0,"line-round-limit"):f
h=A.T(c,A.C(c).c)
B.c.bj(h)
g=s.e.h(0,A.r(s.b)+"-sort-key")
o=[g,b.a,r,q,p,d.a,a0,a5,a4,a1,a3,a2.a,h]
if(l.b(n)||t.f.b(n))o.push(n)
if(k!=null)o.push(k)
if(j!=null)o.push(j)
if(i!=null)o.push(i)
return this.f1(A.c5(o),s,new A.mc(e,b,d,a0,a5,a4,a1,a3,a2,n,j,k,i,h,g))},
cK(a,b,c){return this.cJ(a,b,c,B.H,!1,!1,B.T,!1,!1,!1)},
hD(a,b,c,d){return this.cJ(a,b,c,B.H,!1,!1,B.T,!1,!1,d)},
hE(a,b,c,d,e,f,g,h,i){return this.cJ(a,b,c,d,e,f,g,h,i,!1)},
f1(a,b,c){var s,r,q,p=this,o=p.r.be(a,new A.mh(p,c)),n=p.b
if(!(o>=0&&o<n.length))return A.a(n,o)
s=n[o]
n=b.f
if(n<s.cx)s.cx=n
r=b.r
if(r>s.cy)s.cy=r
q=p.f
r=A.c5(A.b([a,n,r],t.G))
q.a+=r
return o}}
A.mj.prototype={
$1(a){var s=this.a,r=s.h(0,a)
A:{if(t.j.b(r)||t.f.b(r)){s=A.t(s.h(0,a))
break A}s=null
break A}return s},
$S:76}
A.mi.prototype={
$0(){return this.a},
$S:77}
A.md.prototype={
$1(a){var s=A.z(this.a.$1(a))
return(s==null?5:s)*2},
$S:15}
A.mg.prototype={
$1(a){var s,r=A.z(this.a.$1(a))
if(r==null)r=1
s=A.z(this.b.$1(a))
if(s==null)s=0
return r*2+s},
$S:15}
A.me.prototype={
$0(){var s=this,r="fill-extrusion-height",q="fill-extrusion-base",p=null,o=s.a,n=A.oI(o.d),m=s.b,l=A.R(m.h(0,r),0),k=A.R(m.h(0,q),0),j=s.c,i=j==null,h=i?A.R(s.d,"#000000"):A.t("#ffffff"),g=J.j(m.h(0,"fill-extrusion-vertical-gradient"),!1),f=s.e.e.h(0,"fill-extrusion-rounded-corner-distance")
f=A.t(f==null?0:f)
j=i?p:A.it(j)
m=[m.h(0,r),m.h(0,q)]
if(i)m.push(s.d)
return A.td(o.b,o.c,n,B.am,B.H,p,!1,!1,new A.dV(l,k,h,!g,f,j,A.vF(m)),B.T,p,!1,p,!1,!1,p,p,B.a7)},
$S:43}
A.mf.prototype={
$1(a){return 1},
$S:39}
A.mc.prototype={
$0(){var s,r,q,p,o,n=this,m=null,l=n.a,k=l.c,j=l.b
l=A.oI(l.a)
s=n.y
s=t.j.b(s)||t.f.b(s)?A.t(s):m
r=n.z
r=r==null?m:A.t(r)
q=n.Q
q=q==null?m:A.t(q)
p=n.as
p=p==null?m:A.t(p)
o=n.ax
o=o==null?m:A.t(o)
return A.td(k,j,l,n.b,n.c,q,n.d,n.r,m,n.x,s,n.w,r,n.f,n.e,p,o,n.at)},
$S:43}
A.mh.prototype={
$0(){var s=this.a.b
s.push(this.b.$0())
return s.length-1},
$S:10}
A.d5.prototype={
av(){return"BucketKind."+this.b}}
A.bm.prototype={}
A.dN.prototype={
av(){return"DashCap."+this.b}}
A.b3.prototype={
gbN(){return!1}}
A.h6.prototype={}
A.br.prototype={}
A.bN.prototype={}
A.bF.prototype={
gbN(){return!0}}
A.iX.prototype={}
A.cA.prototype={
gbN(){return!0}}
A.jR.prototype={}
A.fp.prototype={}
A.cP.prototype={}
A.ra.prototype={}
A.hl.prototype={
fn(a){return this.bJ(a-4)>0||this.bJ(a+1)>0},
bJ(a){var s,r,q,p,o,n,m,l,k=this.a
if(k.length===0)return 0
if(a<=B.c.gq(k).a)return B.c.gq(k).b
for(s=k.length,r=1;r<s;++r){q=k[r]
p=q.a
o=q.b
if(a<=p){n=k[r-1]
m=n.a
l=n.b
if(l===o)return l
return l+(o-l)*(a-m)/(p-m)}}return B.c.gF(k).b}}
A.lq.prototype={
$1(a){return a.b===0},
$S:80}
A.lr.prototype={
gfp(){var s,r,q,p,o,n,m=this,l=m.z
if(l===$){s=A.aN(t.S)
for(r=m.a,q=r.length,p=m.ay,o=0;o<r.length;r.length===q||(0,A.i)(r),++o){n=r[o].b
if(!(n>=0&&n<p.length))return A.a(p,n)
s.A(0,p[n].c)}m.z!==$&&A.bb()
m.z=s
l=s}return l}}
A.q3.prototype={
$1(a){return t.f.b(a)&&a.h(0,"ref")!=null},
$S:8}
A.k3.prototype={
gbh(){var s,r=this.d.h(0,A.r(this.b)+"-translate")
A:{if(r==null){s=null
break A}s=A.t(r)
break A}return s}}
A.ma.prototype={}
A.q8.prototype={
$1(a){var s,r=this.a.$1(a)
if(A.aO(r)!=null)return r
s=this.b
return s==null?this.c.$1(a):s},
$S:40}
A.q9.prototype={
$1(a){var s,r=this.a.$1(a)
A:{if(r==null){s=this.b.$1(a)
break A}if(typeof r=="number")s=isNaN(r)
else s=!1
if(s){s=this.b.$1(a)
break A}s=r
break A}return s},
$S:1}
A.q6.prototype={
$2(a,b){var s=this.a,r=s.h(0,a)
A:{if(typeof r=="string"){s=r!=="never"
break A}s=J.j(s.h(0,b),!0)
break A}return s},
$S:81}
A.qm.prototype={
$1(a){return typeof a=="number"},
$S:8}
A.oH.prototype={
$1(a){return typeof a=="string"&&A.aO(a)!=null},
$S:8}
A.q0.prototype={
$1(a){var s,r
if(!t.j.b(a))return
s=J.l(a)
if(s.gi(a)===2&&J.j(s.h(a,0),"literal")){r=A.q2(a)
if(r!=null&&!B.c.aa(this.a,new A.q1(r)))this.a.push(r)
return}for(s=s.gn(a);s.k();)this.$1(s.gl())},
$S:9}
A.q1.prototype={
$1(a){return A.zY(a,this.a)},
$S:82}
A.lV.prototype={
kl(a,b,c){var s,r,q,p,o
if(a<this.a)return!1
s=this.b
if(s==null)return!0
r=new A.lX(a)
q=new A.lY(a)
if(0>=s.length)return A.a(s,0)
p=r.$1(s[0])
if(typeof p!=="number")return A.ae(p)
o=!1
if(b>=p){if(2>=s.length)return A.a(s,2)
r=r.$1(s[2])
if(typeof r!=="number")return A.ae(r)
if(b<=r){if(3>=s.length)return A.a(s,3)
r=q.$1(s[3])
if(typeof r!=="number")return A.ae(r)
if(c>=r){if(1>=s.length)return A.a(s,1)
r=q.$1(s[1])
if(typeof r!=="number")return A.ae(r)
r=c<=r}else r=o}else r=o}else r=o
return r}}
A.lW.prototype={
$1(a){return typeof a=="number"},
$S:8}
A.lX.prototype={
$1(a){var s=B.a.a8(1,this.a)
return B.a.E(B.b.J((a+180)/360*s),0,s-1)},
$S:23}
A.lY.prototype={
$1(a){var s=B.a.a8(1,this.a)
return B.a.E(B.b.J(A.qR(a)*s),0,s-1)},
$S:23}
A.cl.prototype={
dz(a){var s,r=this.c
A:{if(typeof r=="string"){s=r
break A}if(t.f.b(r)){s=A.dA(r.h(0,a))
break A}s=null
break A}return s}}
A.bJ.prototype={
gfz(){return 18}}
A.cj.prototype={
gfz(){return 22}}
A.lz.prototype={}
A.lA.prototype={
$1(a){return""},
$S:6}
A.cQ.prototype={
gkc(){return this.b.d},
kd(a){return this.gkc().$1(a)}}
A.fq.prototype={
p(a){return"BidiRun("+this.a+".."+this.b+", "+this.c+")"}}
A.iT.prototype={}
A.dw.prototype={}
A.n7.prototype={
ho(a,b,c,d,e){var s,r=this,q=r.e,p=A.T(q,t.oQ)
r.f!==$&&A.an()
r.f=p
r.iG()
q=r.el(0,q.length)
r.r!==$&&A.an()
r.r=q
r.i5()
for(q=r.jn(),p=q.length,s=0;s<q.length;q.length===p||(0,A.i)(q),++s)r.je(q[s])
r.ir()
r.jC()},
gi(a){return this.e.length},
iG(){var s,r,q,p,o,n,m=A.b([],t.t)
for(s=this.e,r=this.w,q=this.x,p=0;p<s.length;++p){o=s[p]
if(o===B.o||o===B.k||o===B.l)m.push(p)
else if(o===B.u&&m.length!==0){if(0>=m.length)return A.a(m,-1)
r.m(0,m.pop(),p)
q.A(0,p)}}for(q=m.length,n=0;n<m.length;m.length===q||(0,A.i)(m),++n)r.m(0,m[n],s.length)},
el(a,b){var s,r,q,p,o
for(s=this.e,r=this.w,q=a;q<b;++q){if(!(q>=0&&q<s.length))return A.a(s,q)
p=s[q]
if(p===B.h)return 0
if(p===B.i||p===B.E)return 1
if(p===B.o||p===B.k||p===B.l){o=r.h(0,q)
o.toString
q=o}}return 0},
i5(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=this,a0=a.r
a0===$&&A.e()
s=A.b([new A.dw(a0,null,!1)],t.fB)
for(r=a.e,q=a.d,p=a.b,o=q.$flags|0,n=a.w,m=0,l=0,k=0,j=0;j<r.length;++j){i=r[j]
h=B.c.gF(s)
if(B.r===i||B.x===i||B.t===i||B.y===i){g=i===B.r||i===B.t
f=h.a
e=g?(f+1|1)>>>0:(f+2&4294967294)>>>0
if(e<=125&&m===0&&l===0){switch(i.a){case 17:d=B.i
break
case 15:d=B.h
break
default:d=null
break}s.push(new A.dw(e,d,!1))}else if(m===0)++l
d=p+j
o&2&&A.q(q)
if(!(d<q.length))return A.a(q,d)
q[d]=f
continue}if(B.k===i||B.o===i||B.l===i){f=h.a
d=p+j
o&2&&A.q(q)
if(!(d<q.length))return A.a(q,d)
q[d]=f
d=h.b
if(d!=null){c=a.f
c===$&&A.e()
if(!(j<c.length))return A.a(c,j)
c[j]=d}if(i!==B.k)if(i===B.l){d=n.h(0,j)
d.toString
d=a.el(j+1,d)===1
g=d}else g=!1
else g=!0
e=g?(f+1|1)>>>0:(f+2&4294967294)>>>0
if(e<=125&&m===0&&l===0){++k
s.push(new A.dw(e,null,!0))}else ++m
continue}if(B.u===i){if(m>0)--m
else if(k>0){while(!B.c.gF(s).c){if(0>=s.length)return A.a(s,-1)
s.pop()}if(0>=s.length)return A.a(s,-1)
s.pop();--k
l=0}b=B.c.gF(s)
f=p+j
o&2&&A.q(q)
if(!(f<q.length))return A.a(q,f)
q[f]=b.a
f=b.b
if(f!=null){d=a.f
d===$&&A.e()
if(!(j<d.length))return A.a(d,j)
d[j]=f}continue}if(B.z===i){if(m===0)if(l>0)--l
else if(!h.c&&s.length>=2){if(0>=s.length)return A.a(s,-1)
s.pop()}f=p+j
o&2&&A.q(q)
if(!(f<q.length))return A.a(q,f)
q[f]=h.a
continue}if(B.C===i){f=p+j
o&2&&A.q(q)
if(!(f<q.length))return A.a(q,f)
q[f]=a0
continue}if(B.A===i){f=p+j
o&2&&A.q(q)
if(!(f<q.length))return A.a(q,f)
q[f]=h.a
continue}f=p+j
o&2&&A.q(q)
if(!(f<q.length))return A.a(q,f)
q[f]=h.a
f=h.b
if(f!=null){d=a.f
d===$&&A.e()
if(!(j<d.length))return A.a(d,j)
d[j]=f}}},
jn(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=this,a=t.fC,a0=A.b([],a)
for(s=b.e,r=b.d,q=b.b,p=r.length,o=t.t,n=null,m=-1,l=0;l<s.length;++l){k=s[l]
if(k===B.A||k===B.x||k===B.r||k===B.y||k===B.t||k===B.z)continue
if(n!=null){k=q+l
if(!(k<p))return A.a(r,k)
k=r[k]!==m}else k=!0
if(k){n=A.b([],o)
a0.push(n)
k=q+l
if(!(k<p))return A.a(r,k)
m=r[k]}n.push(l)}j=A.u(t.S,t.J)
for(r=a0.length,i=0;i<a0.length;a0.length===r||(0,A.i)(a0),++i){h=a0[i]
j.m(0,B.c.gq(h),h)}g=A.b([],a)
for(a=a0.length,r=b.w,q=b.x,i=0;i<a0.length;a0.length===a||(0,A.i)(a0),++i){h=a0[i]
p=B.c.gq(h)
if(!(p>=0&&p<s.length))return A.a(s,p)
if(s[p]===B.u&&q.t(0,B.c.gq(h)))continue
f=A.b([],o)
for(e=h;;e=c){B.c.v(f,e)
d=J.qV(e)
if(d>>>0!==d||d>=s.length)return A.a(s,d)
p=s[d]
if(!(p===B.o||p===B.k||p===B.l))break
p=r.h(0,d)
p.toString
c=p<s.length?j.h(0,p):null
if(c==null)break}g.push(f)}return g},
eG(a,b){var s,r=this,q=a+b,p=r.e,o=p.length
for(;;){if(!(q>=0&&q<o))break
if(!(q>=0&&q<o))return A.a(p,q)
s=p[q]
if(!(s===B.A||s===B.x||s===B.r||s===B.y||s===B.t||s===B.z)){p=r.d
o=r.b+q
if(!(o<p.length))return A.a(p,o)
return p[o]}q+=b}p=r.r
p===$&&A.e()
return p},
je(a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=this,a0=J.S(a5),a1=a.d,a2=a.b,a3=a2+a0.gq(a5),a4=a1.length
if(!(a3>=0&&a3<a4))return A.a(a1,a3)
s=a1[a3]
r=a.eG(a0.gq(a5),-1)
q=a0.gF(a5)
a3=a.e
if(q>>>0!==q||q>=a3.length)return A.a(a3,q)
a3=a3[q]
if(a3===B.o||a3===B.k||a3===B.l){a3=a.r
a3===$&&A.e()
p=a3}else p=a.eG(q,1)
o=(Math.max(r,s)&1)===1?B.i:B.h
a2+=q
if(!(a2<a4))return A.a(a1,a2)
n=(Math.max(p,a1[a2])&1)===1?B.i:B.h
a1=A.b([],t._)
for(a2=a0.gn(a5);a2.k();){a3=a2.gl()
a4=a.f
a4===$&&A.e()
if(a3>>>0!==a3||a3>=a4.length)return A.a(a4,a3)
a1.push(a4[a3])}m=a1.length
for(l=0;l<m;++l){if(a1[l]!==B.al)continue
if(l===0)a1[l]=o
else{a2=l-1
if(!(a2>=0))return A.a(a1,a2)
k=a1[a2]
a1[l]=k===B.o||k===B.k||k===B.l||k===B.u?B.K:k}}for(j=o,l=0;l<m;++l){i=a1[l]
if(i===B.h||i===B.i||i===B.E)j=i
else if(i===B.m&&j===B.E)a1[l]=B.L}for(l=0;l<m;++l)if(a1[l]===B.E)a1[l]=B.i
for(a2=m-1,l=1;l<a2;l=h){k=a1[l-1]
i=a1[l]
h=l+1
g=a1[h]
if(i===B.aj&&k===B.m&&g===B.m)a1[l]=B.m
else{a3=!1
if(i===B.ak)if(k===g)a3=k===B.m||k===B.L
if(a3)a1[l]=k}}for(l=0;l<m;++l){a2=a1.length
if(!(l>=0&&l<a2))return A.a(a1,l)
if(a1[l]!==B.a0)continue
f=l
for(;;){a3=f<m
if(a3){if(!(f<a2))return A.a(a1,f)
a4=a1[f]===B.a0}else a4=!1
if(!a4)break;++f}if(l>0){a4=l-1
if(!(a4<a2))return A.a(a1,a4)
a4=a1[a4]===B.m}else a4=!1
if(!a4)if(a3){if(!(f<a2))return A.a(a1,f)
a2=a1[f]===B.m
e=a2}else e=!1
else e=!0
if(e)B.c.a7(a1,l,f,B.m)
l=f-1}for(a2=a1.length,l=0;l<m;++l){if(!(l<a2))return A.a(a1,l)
i=a1[l]
if(i===B.aj||i===B.a0||i===B.ak)a1[l]=B.K}for(j=o,l=0;l<m;++l){if(!(l<a2))return A.a(a1,l)
i=a1[l]
if(i===B.h||i===B.i)j=i
else if(i===B.m&&j===B.h)a1[l]=B.h}d=(s&1)===1?B.i:B.h
a.hC(a5,a1,o,d)
for(l=0;l<m;++l){a2=a1.length
if(!(l>=0&&l<a2))return A.a(a1,l)
a3=a1[l]
a4=!0
if(a3!==B.C)if(a3!==B.R)if(a3!==B.S)if(a3!==B.K)a3=a3===B.o||a3===B.k||a3===B.l||a3===B.u
else a3=a4
else a3=a4
else a3=a4
else a3=a4
if(!a3)continue
f=l
for(;;){if(f<m){if(!(f<a2))return A.a(a1,f)
a3=a1[f]
a4=!0
if(a3!==B.C)if(a3!==B.R)if(a3!==B.S)if(a3!==B.K)a3=a3===B.o||a3===B.k||a3===B.l||a3===B.u
else a3=a4
else a3=a4
else a3=a4
else a3=a4}else a3=!1
if(!a3)break;++f}if(l===0)c=o
else{a3=l-1
if(!(a3>=0&&a3<a2))return A.a(a1,a3)
c=A.ox(a1[a3])}if(f===m)b=n
else{if(!(f<a2))return A.a(a1,f)
b=A.ox(a1[f])}B.c.a7(a1,l,f,c==b&&c!=null?c:d)
l=f-1}for(l=0;l<m;++l){a2=a.f
a2===$&&A.e()
a3=a0.h(a5,l)
if(!(l<a1.length))return A.a(a1,l)
a4=a1[l]
if(!(a3>=0&&a3<a2.length))return A.a(a2,a3)
a2[a3]=a4}},
hC(a6,a7,a8,a9){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3=t.A,a4=A.b([],a3),a5=A.b([],a3)
for(a3=J.l(a6),s=this.a,r=this.b,q=J.l(s),p=a5.$flags|0,o=0;o<a3.gi(a6);++o){if(!(o<a7.length))return A.a(a7,o)
if(a7[o]!==B.K)continue
n=A.f9(B.V,3,q.h(s,r+a3.h(a6,o)))
if(n<0)m=null
else{l=n+1
if(!(l<384))return A.a(B.V,l)
l=B.V[l]
k=n+2
if(!(k<384))return A.a(B.V,k)
m=new A.f(l,B.V[k]===0)}if(m==null)continue
j=m.a
if(m.b){if(a5.length===63)break
a5.push(new A.f(A.ur(j),o))
continue}i=A.ur(q.h(s,r+a3.h(a6,o)))
for(h=a5.length-1;h>=0;--h){l=a5[h]
if(l.a!==i)continue
a4.push(new A.f(l.b,o))
l=a5.length
p&1&&A.q(a5,18)
A.av(h,l,l)
a5.splice(h,l-h)
break}}B.c.au(a4,new A.n8())
g=a9===B.h?B.i:B.h
for(s=a4.length,r=this.e,f=0;f<a4.length;a4.length===s||(0,A.i)(a4),++f){q=a4[f]
e=q.a
d=q.b
o=e+1
q=a7.length
b=!1
for(;;){if(!(o<d)){c=!1
break}if(!(o>=0&&o<q))return A.a(a7,o)
h=A.ox(a7[o])
if(h===a9){c=!0
break}if(h===g)b=!0;++o}if(c)a=a9
else if(b){o=e-1
for(;;){if(!(o>=0)){a0=a8
break}if(!(o<q))return A.a(a7,o)
h=A.ox(a7[o])
if(h!=null){a0=h
break}--o}a=a0===g?g:a9}else a=null
if(a==null)continue
for(q=[e,d],l=q.length,a1=0;a1<l;++a1){o=q[a1]
if(!(o>=0&&o<a7.length))return A.a(a7,o)
a7[o]=a
for(a2=o+1;a2<a3.gi(a6);++a2){k=a3.h(a6,a2)
if(!(k>=0&&k<r.length))return A.a(r,k)
if(r[k]!==B.al)break
if(!(a2<a7.length))return A.a(a7,a2)
a7[a2]=a}}}},
ir(){var s,r,q,p,o,n,m,l,k,j,i,h=this
for(s=h.e,r=s.length,q=h.d,p=h.b,o=q.length,n=h.f,m=q.$flags|0,l=0;l<r;++l){k=s[l]
if(k===B.A||k===B.x||k===B.r||k===B.y||k===B.t||k===B.z)continue
k=p+l
if(!(k<o))return A.a(q,k)
j=q[k]
n===$&&A.e()
if(!(l<n.length))return A.a(n,l)
i=n[l]
if((j&1)===0){if(i===B.i){m&2&&A.q(q)
q[k]=j+1}else if(i===B.L||i===B.m){m&2&&A.q(q)
q[k]=j+2}}else if(i===B.h||i===B.m||i===B.L){m&2&&A.q(q)
q[k]=j+1}}},
jC(){var s,r,q,p,o,n,m,l,k,j,i,h,g=this
for(s=g.e,r=s.length,q=r-1,p=g.r,o=g.d,n=g.b,m=o.$flags|0,l=!0;q>=0;--q){k=s[q]
if(k===B.C||k===B.R){p===$&&A.e()
j=n+q
m&2&&A.q(o)
if(!(j<o.length))return A.a(o,j)
o[j]=p
l=!0}else{if(k!==B.S)j=k===B.o||k===B.k||k===B.l||k===B.u||k===B.A||k===B.x||k===B.r||k===B.y||k===B.t||k===B.z
else j=!0
if(j){if(l){p===$&&A.e()
j=n+q
m&2&&A.q(o)
if(!(j<o.length))return A.a(o,j)
o[j]=p}}else l=!1}}for(j=o.length,q=0;q<r;++q){i=s[q]
if(i===B.A||i===B.x||i===B.r||i===B.y||i===B.t||i===B.z){if(q===0){p===$&&A.e()
i=p}else{i=n+(q-1)
if(!(i>=0&&i<j))return A.a(o,i)
i=o[i]}h=n+q
m&2&&A.q(o)
if(!(h<j))return A.a(o,h)
o[h]=i}}},
le(){var s,r,q,p,o,n,m=A.b([],t.t)
for(s=this.e,r=this.d,q=this.b,p=r.length,o=0;o<s.length;++o){n=q+o
if(!(n<p))return A.a(r,n)
m.push(r[n])}return A.v6(m,q)}}
A.n8.prototype={
$2(a,b){return a.a-b.a},
$S:83}
A.cS.prototype={}
A.bR.prototype={
gdq(){var s=this.z
return s>0&&this.d===2?s:1}}
A.eT.prototype={
av(){return"_Skip."+this.b}}
A.k9.prototype={
fe(a,b,c,d){var s,r,q,p=this
p.d=p.b.fN(a)
p.e=b
p.f=c
p.r=d
if(!p.gbd()&&p.d.a===8){for(s=p.c,r=p.w=s.length-1;r>=0;r=--p.w){if(!(r<s.length))return A.a(s,r)
r=s[r]
if((r.c&p.e)>>>0!==0&&!p.fK(r))p.cH()}return}p.w=0
for(s=p.c;r=p.w,q=s.length,r<q;){if(!(r>=0))return A.a(s,r)
r=s[r]
if((r.c&p.e)>>>0!==0&&!p.fK(r)&&p.cH())continue;++p.w}},
cH(){var s,r,q,p=this.d
p===$&&A.e()
p=p.d
s=p.length
r=0
for(;r<p.length;p.length===s||(0,A.i)(p),++r){q=p[r]
if(this.ff(this.d.a,q))return!0}return!1},
dA(a,b){var s,r,q,p
if(b==null){s=this.d
s===$&&A.e()
r=s.b}else r=b
switch(a.d){case 1:return(r&2)!==0
case 2:return(r&4)!==0
case 3:if((r&8)!==0)return!0
if((r&16)!==0){s=this.a.a.y
s===$&&A.e()
if(s==null)s=null
else{q=this.d
q===$&&A.e()
q=s.ko(q.c,a.b)
s=q}return s!==!0}p=r>>>8
return p!==0&&p!==a.e}return!1},
fK(a){return this.dA(a,null)},
f3(a,b,c){var s,r,q,p,o=this
if(o.dA(a,c))return B.aB
if(!o.gbd())s=b&&o.r
else s=!0
r=o.gbd()||b||o.f
q=!1
if(a.Q)if(!a.f)if(s||a.a!==8204)if(r||a.a!==8205)if(!o.gbd()){q=a.a
p=!0
if(q!==847)if(!(q>=6155&&q<=6157))if(q!==6159)q=q>=917536&&q<=917631
else q=p
else q=p
else q=p
q=!q}else q=!0
if(q)return B.fi
return B.aC},
bP(a,b,c,d,e){var s,r,q,p,o=a+b,n=e==null,m=!c,l=this.c
for(;;){if(!(o>=0&&o<l.length))break
A:{if(!(o>=0&&o<l.length))return A.a(l,o)
s=l[o]
r=this.f3(s,c,d)
if(r===B.aB)break A
if(!(!m||(s.c&this.e)>>>0!==0))q=!1
else q=n?null:e.$1(s)
if(q!==!0)p=q==null&&r===B.aC
else p=!0
if(p)return o
if(r===B.aC)return null}o+=b}return null},
bO(a,b,c,d){return this.bP(a,b,c,null,d)},
hf(a,b,c){return this.bP(a,b,!1,null,c)},
he(a,b,c){return this.bP(a,b,!1,c,null)},
dU(a,b){return this.bP(a,b,!1,null,null)},
dD(a,b){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=null,f=A.b([h.w],t.t),e=h.c,d=h.w
if(!(d>=0&&d<e.length))return A.a(e,d)
s=e[d]
r=s.x
q=s.z>0?0:s.y
p=s.gdq()
for(o=r!==0,n=q!==0,m=d,l=g,k=1;k<a;++k,m=j){j=h.hf(m,1,new A.kn(b,k))
if(j==null)return g
f.push(j)
if(j>>>0!==j||j>=e.length)return A.a(e,j)
i=e[j]
if(o&&n){if(r===i.x)d=q!==(i.z>0?0:i.y)
else d=!0
if(d){if(l==null)l=h.iz(r)
if(!l)return g}}else{d=i.x
if(d!==0)d=(i.z>0?0:i.y)!==0&&d!==r
else d=!1
if(d)return g}d=i.z
p+=d>0&&i.d===2?d:1}return new A.f(f,p)},
iz(a){var s,r=this.w-1,q=this.c,p=q.length
for(;;){if(r>=0){if(!(r<p))return A.a(q,r)
s=q[r].x===a}else s=!1
if(!s)break
if(!(r>=0&&r<p))return A.a(q,r)
s=q[r]
if((s.z>0?0:s.y)===0)return this.f3(s,!1,null)===B.aB;--r}return!1},
eF(a,b){var s,r,q=this.w
for(s=0;s<a;++s,q=r){r=this.bO(q,-1,!0,new A.kf(b,s))
if(r==null)return!1}return!0},
eE(a,b,c){var s,r,q
for(s=a,r=0;r<b;++r,s=q){q=this.bO(s,1,!0,new A.ke(c,r))
if(q==null)return!1}return!0},
cg(a,b){var s,r,q,p,o,n,m,l,k,j=this,i=j.c,h=j.w
if(!(h>=0&&h<i.length))return A.a(i,h)
s=i[h]
i=j.a.a.a
switch(i.getUint16(a,!1)){case 1:r=A.aI(i,a+i.getUint16(a+2,!1),s.b)
if(r<0||r>=i.getUint16(a+4,!1))return!1
q=i.getUint16(a+6+r*2,!1)
if(q===0)return!1
p=a+q
for(h=p+2,o=0;o<i.getUint16(p,!1);++o){n=new A.km(j)
if(j.f_(p+i.getUint16(h+o*2,!1),b,n,n,n))return!0}return!1
case 2:m={}
if(A.aI(i,a+i.getUint16(a+2,!1),s.b)<0)return!1
m.a=m.b=m.c=null
h=a+4
l=a+6
if(b){m.c=a+i.getUint16(h,!1)
h=m.b=a+i.getUint16(l,!1)
m.a=a+i.getUint16(a+8,!1)
l=a+10}else h=m.c=m.a=m.b=a+i.getUint16(h,!1)
k=A.c3(i,h,s.b)
if(k>=i.getUint16(l,!1))return!1
q=i.getUint16(l+2+k*2,!1)
if(q===0)return!1
p=a+q
for(h=p+2,o=0;o<i.getUint16(p,!1);++o)if(j.f_(p+i.getUint16(h+o*2,!1),b,new A.kj(m,j),new A.kk(m,j),new A.kl(m,j)))return!0
return!1
case 3:return j.hV(a,b)}return!1},
f_(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i,h=this,g={}
g.a=g.b=0
g.c=null
s=a+2
r=h.a.a
if(b){r=r.a
q=r.getUint16(a,!1)
g.b=s
p=a+(2+q*2)
o=r.getUint16(p,!1)
g.c=p+2
p+=2+Math.max(0,o-1)*2
n=r.getUint16(p,!1)
g.a=p+2
p+=2+n*2
m=r.getUint16(p,!1)
l=p+2}else{r=r.a
o=r.getUint16(a,!1)
m=r.getUint16(s,!1)
k=a+4
g.c=k
l=k+Math.max(0,o-1)*2
q=0
n=0}if(o===0)return!1
j=h.dD(o,new A.kg(g,d))
if(j==null)return!1
i=j.a
if(!h.eF(q,new A.kh(g,c)))return!1
if(!h.eE(B.c.gF(i),n,new A.ki(g,e)))return!1
h.e3(i,l,m)
return!0},
hV(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=this,e={},d=a+2
e.a=0
if(b){s=f.a.a.a.getUint16(d,!1)
e.a=d+2
r=d+(2+s*2)}else{r=d
s=0}q=f.a.a.a
p=q.getUint16(b?r:d,!1)
e.b=null
if(b){o=e.b=r+2
d=r+(2+p*2)}else{o=e.b=a+6
d=r}if(p===0)return!1
n=new A.kd(f,a)
m=f.c
l=f.w
if(!(l>=0&&l<m.length))return A.a(m,l)
if(!n.$2(m[l],o))return!1
k=e.c=0
if(b){k=q.getUint16(d,!1)
e.c=d+2
d+=2+k*2
j=q.getUint16(d,!1)
i=d+2}else{j=q.getUint16(a+4,!1)
i=o+p*2}h=f.dD(p,new A.ka(e,n))
if(h==null)return!1
g=h.a
if(!f.eF(s,new A.kb(e,n)))return!1
if(!f.eE(B.c.gF(g),k,new A.kc(e,n)))return!1
f.e3(g,i,j)
return!0},
e3(a,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this,b=B.c.gF(a)+1
for(s=a.$flags|0,r=c.c,q=c.a.a.a,p=t.S,o=0;o<a1;++o){n=a0+o*4
m=q.getUint16(n,!1)
l=q.getUint16(n+2,!1)
if(m>=a.length)continue
k=r.length
n=a[m]
if(n>=k)continue
c.w=n
if(!c.j2(l))continue
j=r.length-k
if(j===0)continue
b+=j
n=a.length
if(!(m<n))return A.a(a,m)
i=a[m]
if(b<i){j+=i-b
b=i}h=m+1
if(j>0){B.c.fL(a,h,A.aa(j,0,!1,p))
for(g=h+j,n=a.length,f=h;f<g;++f){e=f-1
if(!(e<n))return A.a(a,e)
e=a[e]
if(!(f<n))return A.a(a,f)
a[f]=e+1}for(;g<n;++g)a[g]=a[g]+j}else{d=Math.min(-j,n-h)
e=h+d
s&1&&A.q(a,18)
A.av(h,e,n)
a.splice(h,e-h)
for(n=a.length,g=h;g<n;++g)a[g]=a[g]-d}}c.w=b},
j2(a){var s,r,q=this
if(q.x<64){r=q.b
r=a>=r.a.getUint16(r.f,!1)}else r=!0
if(r)return!1
r=q.d
r===$&&A.e()
s=r
q.d=q.b.fN(a);++q.x
try{if(!q.gbd()&&q.d.a===8)return!1
r=q.cH()
return r}finally{--q.x
q.d=s}}}
A.kn.prototype={
$1(a){return this.a.$2(a,this.b)},
$S:14}
A.kf.prototype={
$1(a){return this.a.$2(a,this.b)},
$S:14}
A.ke.prototype={
$1(a){return this.a.$2(a,this.b)},
$S:14}
A.km.prototype={
$2(a,b){return a.b===this.a.a.a.a.getUint16(b,!1)},
$S:5}
A.kj.prototype={
$2(a,b){var s=this.b.a.a.a
return A.c3(s,this.a.c,a.b)===s.getUint16(b,!1)},
$S:5}
A.kk.prototype={
$2(a,b){var s=this.b.a.a.a
return A.c3(s,this.a.b,a.b)===s.getUint16(b,!1)},
$S:5}
A.kl.prototype={
$2(a,b){var s=this.b.a.a.a
return A.c3(s,this.a.a,a.b)===s.getUint16(b,!1)},
$S:5}
A.kg.prototype={
$2(a,b){return this.b.$2(a,this.a.c+(b-1)*2)},
$S:5}
A.kh.prototype={
$2(a,b){return this.b.$2(a,this.a.b+b*2)},
$S:5}
A.ki.prototype={
$2(a,b){return this.b.$2(a,this.a.a+b*2)},
$S:5}
A.kd.prototype={
$2(a,b){var s=this.a.a.a.a
return A.aI(s,this.b+s.getUint16(b,!1),a.b)>=0},
$S:5}
A.ka.prototype={
$2(a,b){return this.b.$2(a,this.a.b+b*2)},
$S:5}
A.kb.prototype={
$2(a,b){return this.b.$2(a,this.a.a+b*2)},
$S:5}
A.kc.prototype={
$2(a,b){return this.b.$2(a,this.a.c+b*2)},
$S:5}
A.ji.prototype={
aR(a){var s=this.b.h(0,a)
return s==null?A.Z(A.bH("Font has no "+a+" table",null,null)):s},
jO(a,b){var s,r,q,p=this.r
p===$&&A.e()
s=p.b9(a)
if(b.length===0)return s
r=this.at
if(r==null)return p.ld(a,b)
p=this.ax
q=p==null?null:p.h(0,a)
if(q==null)q=new A.f(0,a)
return s+B.b.M(r.fA(q.a,q.b,b))}}
A.dd.prototype={
lg(a){var s,r=this.a,q=r.w
q===$&&A.e()
if(q==null)return this
s=q.kE(a)
if(B.n.a4(s,new A.jj()))q=new Float64Array(0)
else q=s
return A.wW(r,q)},
b9(a){var s,r=this.c,q=r.length
if(a>=q)return 0
if(!(a>=0))return A.a(r,a)
s=r[a]
if(s>=0)return s
q=this.a.jO(a,this.b)
r.$flags&2&&A.q(r)
r[a]=q
return q}}
A.jj.prototype={
$1(a){return a===0},
$S:21}
A.mB.prototype={
hk(a,b){var s,r,q,p,o,n,m=this,l=m.a,k=l.getUint16(b+2,!1),j=A.u(t.gn,t.S)
for(s=b+4,r=0;r<k;++r){q=s+r*8
j.m(0,new A.f(l.getUint16(q,!1),l.getUint16(q+2,!1)),b+l.getUint32(q+4,!1))}for(p=0;p<9;++p){o=B.cb[p]
n=j.h(0,o)
if(n==null||!B.c.t(B.bU,l.getUint16(n,!1)))continue
m.b=n
m.d=o.$s===B.b2.$s&&J.j(o.a,3)&&J.j(o.b,0)
break}m.c=j.h(0,B.d1)},
ag(a){var s,r=this,q=r.b
if(q==null)return 0
s=r.eD(q,a)
if(s===0&&r.d&&a<=255)return r.eD(q,61440+a)
return s},
eD(a,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=this.a
switch(b.getUint16(a,!1)){case 0:return a0<256?b.getUint8(a+6+a0):0
case 4:if(a0>65535)return 0
s=b.getUint16(a+6,!1)/2|0
r=a+14
q=s*2
p=r+q+2
o=p+q
n=s-1
for(m=0;m<=n;){l=B.a.L(m+n,1)
k=l*2
if(a0>b.getUint16(r+k,!1)){m=l+1
continue}j=b.getUint16(p+k,!1)
if(a0<j){n=l-1
continue}i=b.getUint16(o+k,!1)
k=o+q+k
h=b.getUint16(k,!1)
if(h===0)return a0+i&65535
g=b.getUint16(k+h+(a0-j)*2,!1)
return g===0?0:g+i&65535}return 0
case 6:f=b.getUint16(a+6,!1)
e=b.getUint16(a+8,!1)
d=a0-f
return d>=0&&d<e?b.getUint16(a+10+d*2,!1):0
case 12:n=b.getUint32(a+12,!1)-1
for(q=a+16,m=0;m<=n;){l=B.a.L(m+n,1)
c=q+l*12
if(a0<b.getUint32(c,!1))n=l-1
else if(a0>b.getUint32(c+4,!1))m=l+1
else return b.getUint32(c+8,!1)+a0-b.getUint32(c,!1)}return 0}return 0},
lc(a,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=null,b=this.c
if(b==null)return c
s=this.a
r=s.getUint32(b+6,!1)
for(q=b+10,p=0;p<r;++p){o=q+p*11
if((s.getUint16(o,!1)<<8|s.getUint8(o+2))>>>0!==a0)continue
n=s.getUint32(o+3,!1)
m=s.getUint32(o+7,!1)
if(m!==0){l=b+m
k=s.getUint32(l,!1)-1
for(q=l+4,j=0;j<=k;){i=B.a.L(j+k,1)
h=q+i*5
g=(s.getUint16(h,!1)<<8|s.getUint8(h+2))>>>0
if(a<g)k=i-1
else if(a>g)j=i+1
else return s.getUint16(h+3,!1)}}if(n!==0){l=b+n
for(q=l+4,f=0;f<s.getUint32(l,!1);++f){h=q+f*4
e=(s.getUint16(h,!1)<<8|s.getUint8(h+2))>>>0
if(a>=e&&a<=e+s.getUint8(h+3)){d=this.ag(a)
return d===0?c:d}}}return c}return c}}
A.fR.prototype={
lf(a5,a6,a7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3=this,a4={}
a4.a=0
for(s=a3.c,r=s.length,q=0,p=0;q<r;++q,p=a2){o=s[q]
n=o-p+1
if(n>=2){m=new A.jC(a4,a3,n)
l=new A.jD(a4,a3,n)
k=new A.jB(a4,a3,n)
j=0
for(;;){p=j<n
if(!(p&&!k.$1(j)))break;++j}if(p){i=m.$1(j)
h=l.$1(j)}else{j=n-1
p=m.$1(j)
g=m.$1(0)
if(typeof p!=="number")return p.af()
if(typeof g!=="number")return A.ae(g)
i=(p+g)/2
g=l.$1(j)
p=l.$1(0)
if(typeof g!=="number")return g.af()
if(typeof p!=="number")return A.ae(p)
h=(g+p)/2}a6.$2(i,h)
f=k.$1(j)?n:n+1
for(e=!1,d=0,c=0,b=1;b<=f;++b){a=b===f
a0=a?i:m.$1(j+b)
a1=a?h:l.$1(j+b)
if(a||k.$1(j+b)){if(e)a7.$4(d,c,a0,a1)
else a5.$2(a0,a1)
e=!1}else{if(e)a7.$4(d,c,(d+a0)/2,(c+a1)/2)
c=a1
d=a0
e=!0}}}a2=o+1
a4.a=a2}}}
A.jC.prototype={
$1(a){var s=this.b.a,r=(this.a.a+B.a.N(a,this.c))*2
if(!(r>=0&&r<s.length))return A.a(s,r)
return s[r]},
$S:4}
A.jD.prototype={
$1(a){var s=this.b.a,r=(this.a.a+B.a.N(a,this.c))*2+1
if(!(r>=0&&r<s.length))return A.a(s,r)
return s[r]},
$S:4}
A.jB.prototype={
$1(a){var s=this.b.b,r=this.a.a+B.a.N(a,this.c)
if(!(r>=0&&r<s.length))return A.a(s,r)
return s[r]!==0},
$S:7}
A.dx.prototype={}
A.jK.prototype={
b9(a){return this.a.getUint16(this.f+Math.min(a,this.r-1)*4,!1)},
ex(a){var s=this.r,r=this.a,q=this.f
return a<s?r.getInt16(q+a*4+2,!1):r.getInt16(q+s*4+(a-s)*2,!1)},
fP(a,b){var s,r,q,p,o,n,m,l,k,j,i,h
if(a>=this.c)return null
s=this.d_(a,b,0)
r=-s.e[0]
q=s.a
p=q.length
o=p*2
n=new Float64Array(o)
for(m=s.b,l=m.length,k=0;k<p;++k){j=k*2
i=q[k]
if(!(j<o))return A.a(n,j)
n[j]=i+r;++j
if(!(k<l))return A.a(m,k)
i=m[k]
if(!(j<o))return A.a(n,j)
n[j]=i}q=A.b([],t.t)
for(p=s.c,o=p.length,h=0;h<p.length;p.length===o||(0,A.i)(p),++h)q.push(p[h]?1:0)
return new A.fR(n,new Uint8Array(A.N(q)),new Uint16Array(A.N(s.d)))},
k9(a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=this
if(a0>=a.c)return B.aw
s=a.eS(a0)
r=s.a
if(s.b<=r)return B.aw
if(a1.length===0){q=a.e+r
p=a.a
o=p.getInt16(q+2,!1)
n=p.getInt16(q+4,!1)
m=p.getInt16(q+6,!1)
l=p.getInt16(q+8,!1)
return new A.aL([a.ex(a0),Math.max(n,l),Math.abs(m-o),-Math.abs(l-n)])}k=a.fP(a0,a1)
if(k.c.length===0)return B.aw
j=k.a
p=j.length
if(0>=p)return A.a(j,0)
i=j[0]
if(1>=p)return A.a(j,1)
h=j[1]
for(g=h,f=i,e=2;e<p;e+=2){d=j[e]
i=Math.min(i,d)
f=Math.max(f,d)
d=e+1
if(!(d<p))return A.a(j,d)
d=j[d]
h=Math.min(h,d)
g=Math.max(g,d)}c=B.b.P(i)
b=B.b.P(g)
return new A.aL([c,b,B.b.P(f-c),B.b.P(h-b)])},
ld(a,b){var s
if(a>=this.c)return 0
s=this.d_(a,b,0).e
return Math.max(0,B.b.M(s[2]-s[0]))},
eS(a){var s=this.a,r=this.d
if(this.b){r+=a*4
r=new A.f(s.getUint32(r,!1),s.getUint32(r+4,!1))
s=r}else{r+=a*2
r=new A.f(s.getUint16(r,!1)*2,s.getUint16(r+2,!1)*2)
s=r}return s},
d_(a,b,c){var s,r,q,p=this,o=p.eS(a),n=o.a,m=p.e+n,l=o.b<=n,k=l?0:p.a.getInt16(m+2,!1),j=k-p.ex(a),i=new Float64Array(8)
i[0]=j
i[2]=j+p.b9(a)
if(l){s=t.n
r=new A.dx(A.b([],s),A.b([],s),A.b([],t.u),A.b([],t.t),i)
p.dj(a,b,r,null)
return r}q=p.a.getInt16(m,!1)
return q>=0?p.jr(a,m,q,b,i):p.hP(a,m,b,i,c)},
jr(a,b,a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=A.b([],t.t)
for(s=this.a,r=b+10,q=0;q<a0;++q)c.push(s.getUint16(r+q*2,!1))
p=c.length===0?0:B.c.gF(c)+1
o=r+a0*2
o+=2+s.getUint16(o,!1)
n=new Uint8Array(p)
for(q=0;q<p;){m=o+1
l=s.getUint8(o)
k=q+1
if(!(q>=0&&q<p))return A.a(n,q)
n[q]=l
if((l&8)!==0){o=m+1
j=s.getUint8(m)
q=k
for(;;){if(!(j>0&&q<p))break
k=q+1
if(!(q>=0&&q<p))return A.a(n,q)
n[q]=l;--j
q=k}}else{q=k
o=m}}r=t.i
i=A.aa(p,0,!1,r)
h=A.aa(p,0,!1,r)
for(g=0,q=0;q<p;++q){if(!(q<p))return A.a(n,q)
l=n[q]
if((l&2)!==0){m=o+1
f=s.getUint8(o)
g+=(l&16)!==0?f:-f
o=m}else if((l&16)===0){g+=s.getInt16(o,!1)
o+=2}if(!(q<p))return A.a(i,q)
i[q]=g}for(g=0,q=0;q<p;++q){if(!(q<p))return A.a(n,q)
l=n[q]
if((l&4)!==0){m=o+1
f=s.getUint8(o)
g+=(l&32)!==0?f:-f
o=m}else if((l&32)===0){g+=s.getInt16(o,!1)
o+=2}if(!(q<p))return A.a(h,q)
h[q]=g}s=A.b([],t.u)
for(e=0;e<p;++e)s.push((n[e]&1)!==0)
d=new A.dx(i,h,s,c,a2)
this.dj(a,a1,d,c)
return d},
hP(b8,b9,c0,c1,c2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6=A.b([],t.o5),b7=b9+10
for(s=this.a;;){r=s.getUint16(b7,!1)
q=s.getUint16(b7+2,!1)
b7+=4
p=(r&2)!==0
if((r&1)!==0){o=p?s.getInt16(b7,!1):s.getUint16(b7,!1)
n=b7+2
m=p?s.getInt16(n,!1):s.getUint16(n,!1)
b7+=4}else{o=p?s.getInt8(b7):s.getUint8(b7)
n=b7+1
m=p?s.getInt8(n):s.getUint8(n)
b7+=2}l=0
k=0
if((r&8)!==0){j=s.getInt16(b7,!1)/16384
b7+=2
i=j}else if((r&64)!==0){i=s.getInt16(b7,!1)/16384
j=s.getInt16(b7+2,!1)/16384
b7+=4}else if((r&128)!==0){i=s.getInt16(b7,!1)/16384
l=s.getInt16(b7+2,!1)/16384
k=s.getInt16(b7+4,!1)/16384
j=s.getInt16(b7+6,!1)/16384
b7+=8}else{i=1
j=1}b6.push(new A.ie([i,o,m,l,k,j,r,q]))
if((r&32)===0)break}s=t.n
n=A.b([],s)
for(h=b6.length,g=0;g<b6.length;b6.length===h||(0,A.i)(b6),++g){f=b6[g].a
n.push((f[6]&2)!==0?f[1]:0)}h=A.b([],s)
for(f=b6.length,g=0;g<b6.length;b6.length===f||(0,A.i)(b6),++g){e=b6[g].a
h.push((e[6]&2)!==0?e[2]:0)}f=t.u
e=t.t
this.dj(b8,c0,new A.dx(n,h,A.b([],f),A.b([],e),c1),null)
d=A.b([],s)
s=A.b([],s)
f=A.b([],f)
e=A.b([],e)
c=new A.dx(d,s,f,e,c1)
if(c2>8)return c
for(b=A.jT(b6,0,t.aI),a=J.D(b.a),b=b.b,a0=new A.ca(a,b),a1=c2+1;a0.k();){a2=a0.c
a2=a2>=0?new A.f(b+a2,a.gl()):A.Z(A.ai())
a3=a2.a
a2=a2.b.a
a4=this.d_(a2[7],c0,a1)
a5=d.length
for(a6=a4.a,a7=a4.b,a8=0;a8<a6.length;++a8){a9=a6[a8]
if(!(a8<a7.length))return A.a(a7,a8)
b0=a7[a8]
d.push(a2[0]*a9+a2[4]*b0)
s.push(a2[3]*a9+a2[5]*b0)}B.c.v(f,a4.c)
for(a6=a4.d,a7=a6.length,g=0;g<a6.length;a6.length===a7||(0,A.i)(a6),++g)e.push(a5+a6[g])
a6=a2[6]
if((a6&2)!==0){if(!(a3>=0&&a3<n.length))return A.a(n,a3)
b1=n[a3]
if(!(a3<h.length))return A.a(h,a3)
b2=h[a3]
if((a6&2048)!==0&&(a6&4096)===0){b3=a2[0]*b1+a2[4]*b2
b2=a2[3]*b1+a2[5]*b2
b1=b3}if((a6&4)!==0){b1=B.b.P(b1)
b2=B.b.P(b2)}}else{b4=a2[1]
b5=a5+a2[2]
if(b4>=a5||b5>=d.length){b1=0
b2=0}else{a6=d.length
if(!(b4>=0&&b4<a6))return A.a(d,b4)
a7=d[b4]
if(!(b5>=0&&b5<a6))return A.a(d,b5)
b1=a7-d[b5]
a7=s.length
if(!(b4<a7))return A.a(s,b4)
a6=s[b4]
if(!(b5<a7))return A.a(s,b5)
b2=a6-s[b5]}}for(a6=d.length,a7=s.length,a8=a5;a8<a6;++a8){d[a8]=d[a8]+b1
if(!(a8<a7))return A.a(s,a8)
s[a8]=s[a8]+b2}if((a2[6]&512)!==0)B.n.bL(c1,0,a4.e)}return c},
dj(c8,c9,d0,d1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5=this,c6=null,c7=c5.w
if(c7==null||c9.length===0)return
s=c5.a
r=s.getUint16(c7+4,!1)
if(r!==c9.length||c8>=s.getUint16(c7+12,!1))return
q=(s.getUint16(c7+14,!1)&1)!==0
p=c7+20
o=q?s.getUint32(p+c8*4,!1):s.getUint16(p+c8*2,!1)*2
if((q?s.getUint32(p+c8*4+4,!1):s.getUint16(p+c8*2+2,!1)*2)<=o)return
n=c7+s.getUint32(c7+16,!1)+o
m=c7+s.getUint32(c7+8,!1)
l=d0.a
k=l.length
j=k+4
i=t.i
h=A.T(l,i)
g=A.T(d0.b,i)
f=s.getUint16(n,!1)
e=n+s.getUint16(n+2,!1)
if((f&32768)!==0){d=c5.eU(e)
c=d.a
e=d.b}else c=c6
b=n+4
for(l=f&4095,i=d1!=null,a=t.y,a0=r*2,a1=r*4,a2=0;a2<l;++a2,e=b0){a3={}
a4=s.getUint16(b,!1)
a5=s.getUint16(b+2,!1)
b+=4
a3.a=null
if((a5&32768)!==0){a3.a=b
b+=a0}else a3.a=m+(a5&4095)*r*2
a3.b=a3.c=null
if((a5&16384)!==0){a3.c=b
a6=a3.b=b+a0
a7=b+a1
a8=a6
a6=b
b=a7}else{a8=c6
a6=a8}a6=a6==null?c6:new A.jL(a3,c5)
a8=a8==null?c6:new A.jM(a3,c5)
a9=A.vG(c9,new A.jN(a3,c5),a6,a8)
b0=e+a4
if(a9===0)continue
if((a5&8192)!==0){b1=c5.eU(e)
b2=b1.a
b3=b1.b}else{b2=c
b3=e}a6=b2==null
b4=a6?c6:b2.length
if(b4==null)b4=j
b5=c5.eT(b3,b4)
b6=b5.a
b7=c5.eT(b5.b,b4).a
if(a6){for(b8=0;b8<j;++b8){if(!(b8<b6.length))return A.a(b6,b8)
a6=b6[b8]
if(!(b8<b7.length))return A.a(b7,b8)
A.ty(d0,k,b8,a6*a9,b7[b8]*a9)}continue}b9=new Float64Array(j)
c0=new Float64Array(j)
c1=A.aa(j,!1,!1,a)
for(a6=b2.length,a8=b6.length,c2=b7.length,c3=0;c3<a6;++c3){b8=b2[c3]
if(b8>=j)continue
if(!(b8>=0))return A.a(b9,b8)
c4=b9[b8]
if(!(c3<a8))return A.a(b6,c3)
b9[b8]=c4+b6[c3]
c4=c0[b8]
if(!(c3<c2))return A.a(b7,c3)
c0[b8]=c4+b7[c3]
c1[b8]=!0}if(i)A.x4(h,g,d1,b9,c0,c1)
for(b8=0;b8<j;++b8){a6=b9[b8]
if(a6!==0||c0[b8]!==0)A.ty(d0,k,b8,a6*a9,c0[b8]*a9)}}},
eU(a){var s,r,q,p,o,n=this.a,m=a+1,l=n.getUint8(a)
if(l===0)return new A.f(null,m)
if((l&128)!==0){a=m+1
l=((l&127)<<8|n.getUint8(m))>>>0}else a=m
s=A.b([],t.t)
for(r=0;s.length<l;){m=a+1
q=n.getUint8(a)
p=(q&128)!==0
o=(q&127)+1
a=m
for(;;){if(!(o>0&&s.length<l))break
r+=p?n.getUint16(a,!1):n.getUint8(a)
a+=p?2:1
s.push(r);--o}}return new A.f(s,a)},
eT(a,b){var s,r,q,p,o,n,m,l=A.b([],t.t)
for(s=this.a;l.length<b;){r=a+1
q=s.getUint8(a)
p=(q&63)+1
o=(q&64)!==0
n=(q&128)!==0
a=r
m=0
for(;;){if(!(m<p&&l.length<b))break
if(n)l.push(0)
else if(o){l.push(s.getInt16(a,!1))
a+=2}else{l.push(s.getInt8(a));++a}++m}}return new A.f(l,a)}}
A.jN.prototype={
$1(a){return this.b.a.getInt16(this.a.a+a*2,!1)/16384},
$S:4}
A.jL.prototype={
$1(a){var s=this.a.c
s.toString
return this.b.a.getInt16(s+a*2,!1)/16384},
$S:4}
A.jM.prototype={
$1(a){var s=this.a.b
s.toString
return this.b.a.getInt16(s+a*2,!1)/16384},
$S:4}
A.kY.prototype={
gbd(){return!0},
ff(a,b){var s,r=this
switch(a){case 1:s=r.js(b)
break
case 2:s=r.io(b)
break
case 3:s=r.hY(b)
break
case 4:s=r.iD(b)
break
case 5:s=r.iE(b)
break
case 6:s=r.iF(b)
break
case 7:s=r.cg(b,!1)
break
case 8:s=r.cg(b,!0)
break
default:s=!1
break}return s},
b5(a,b,c,d){var s,r,q,p={}
p.a=c
s=new A.l_(p,this)
p=new A.kZ(p,this,d)
if((b&1)!==0){r=a.cx
q=s.$0()
if(typeof q!=="number")return A.ae(q)
a.cx=r+q}if((b&2)!==0){r=a.cy
q=s.$0()
if(typeof q!=="number")return A.ae(q)
a.cy=r+q}if((b&4)!==0){r=a.ch
q=s.$0()
if(typeof q!=="number")return A.ae(q)
a.ch=r+q}if((b&8)!==0)s.$0()
if((b&16)!==0){s=a.cx
r=p.$0()
if(typeof r!=="number")return A.ae(r)
a.cx=s+r}if((b&32)!==0){s=a.cy
r=p.$0()
if(typeof r!=="number")return A.ae(r)
a.cy=s+r}if((b&64)!==0){s=a.ch
p=p.$0()
if(typeof p!=="number")return A.ae(p)
a.ch=s+p}},
cR(a,b){var s,r,q,p,o
if(b===0)return 0
s=a+b
r=this.a
q=r.a
p=q.a
if(p.getUint16(s+4,!1)!==32768)return 0
q=q.y
q===$&&A.e()
o=q==null?null:q.e
if(o==null)return 0
return B.b.M(o.fA(p.getUint16(s,!1),p.getUint16(s+2,!1),r.b))},
bR(a){var s=this.a.a.a,r=s.getInt16(a+2,!1),q=s.getInt16(a+4,!1)
if(s.getUint16(a,!1)===3){r+=this.cR(a,s.getUint16(a+6,!1))
q+=this.cR(a,s.getUint16(a+8,!1))}return new A.f(r,q)},
eq(a){var s=this.a.a.a,r=s.getUint16(a+2,!1),q=this.c,p=this.w
if(!(p>=0&&p<q.length))return A.a(q,p)
return A.aI(s,a+r,q[p].b)},
js(a){var s,r,q,p=this,o=p.eq(a)
if(o<0)return!1
s=p.a.a.a
r=s.getUint16(a+4,!1)
switch(s.getUint16(a,!1)){case 1:s=p.c
q=p.w
if(!(q>=0&&q<s.length))return A.a(s,q)
p.b5(s[q],r,a+6,a)
break
case 2:if(o>=s.getUint16(a+6,!1))return!1
s=p.c
q=p.w
if(!(q>=0&&q<s.length))return A.a(s,q)
p.b5(s[q],r,a+8+o*A.r8(r),a)
break
default:return!1}++p.w
return!0},
io(a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3=this,a4=a3.eq(a5)
if(a4<0)return!1
s=a3.dU(a3.w,1)
if(s==null)return!1
r=a3.a.a.a
q=r.getUint16(a5+4,!1)
p=r.getUint16(a5+6,!1)
o=A.r8(q)
n=A.r8(p)
m=a3.c
l=a3.w
k=m.length
if(!(l>=0&&l<k))return A.a(m,l)
j=m[l]
if(s>>>0!==s||s>=k)return A.a(m,s)
i=m[s]
switch(r.getUint16(a5,!1)){case 1:if(a4>=r.getUint16(a5+8,!1))return!1
h=a5+r.getUint16(a5+10+a4*2,!1)
g=2+o+n
f=r.getUint16(h,!1)-1
m=h+2
d=0
for(;;){if(!(d<=f)){e=-1
break}c=B.a.L(d+f,1)
e=m+c*g
b=r.getUint16(e,!1)
l=i.b
if(l<b)f=c-1
else if(l>b)d=c+1
else break}if(e<0)return!1
r=e+2
a3.b5(j,q,r,h)
a3.b5(i,p,r+o,h)
break
case 2:a=A.c3(r,a5+r.getUint16(a5+8,!1),j.b)
a0=A.c3(r,a5+r.getUint16(a5+10,!1),i.b)
a1=r.getUint16(a5+12,!1)
a2=r.getUint16(a5+14,!1)
if(a>=a1||a0>=a2)return!1
g=a5+16+(a*a2+a0)*(o+n)
a3.b5(j,q,g,a5)
a3.b5(i,p,g+o,a5)
break
default:return!1}a3.w=p!==0?s+1:s
return!0},
hY(a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this,b=c.a.a.a,a=a2+b.getUint16(a2+2,!1),a0=c.c,a1=c.w
if(!(a1>=0&&a1<a0.length))return A.a(a0,a1)
s=a0[a1]
r=A.aI(b,a,s.b)
if(r<0||r>=b.getUint16(a2+4,!1))return!1
a1=a2+6
q=b.getUint16(a1+r*4,!1)
if(q===0)return!1
p=c.dU(c.w,-1)
if(p==null)return!1
if(p>>>0!==p||p>=a0.length)return A.a(a0,p)
o=a0[p]
n=A.aI(b,a,o.b)
if(n<0||n>=b.getUint16(a2+4,!1))return!1
m=b.getUint16(a1+n*4+2,!1)
if(m===0)return!1
l=c.bR(a2+m)
k=l.a
j=c.bR(a2+q)
i=j.a
if(c.y){b=B.b.P(k)
a1=o.cx
h=b+a1
o.ch-=h
o.cx=a1-h
s.ch=B.b.P(i)+s.cx}else{o.ch=B.b.P(k)+o.cx
b=B.b.P(i)
a1=s.cx
h=b+a1
s.ch-=h
s.cx=a1-h}g=c.w
f=j.b-l.b
b=c.d
b===$&&A.e()
if((b.b&1)===0){f=-f
e=g
g=p}else e=p
c.e7(e,g)
b=a0.length
if(!(e>=0&&e<b))return A.a(a0,e)
a1=a0[e]
a1.dx=2
d=g-e
a1.db=d
a1.cy=f
if(!(g>=0&&g<b))return A.a(a0,g)
b=a0[g]
if(b.db===-d)b.cy=b.db=0;++c.w
return!0},
e7(a,b){var s,r,q,p=this.c
if(!(a>=0&&a<p.length))return A.a(p,a)
s=p[a]
r=s.db
if(r===0||(s.dx&2)===0)return
s.db=0
q=a+r
if(q===b)return
this.e7(q,b)
if(!(q>=0&&q<p.length))return A.a(p,q)
p=p[q]
p.cy=-s.cy
p.db=-r
p.dx=s.dx},
e6(a,b){var s,r,q,p,o,n=this
for(s=n.w-1,r=n.c,q=n.a.a.a;s>=0;--s){if(!(s<r.length))return A.a(r,s)
p=r[s]
if(n.dA(p,8))continue
if((p.c&n.e)>>>0===0)continue
if(p.Q&&!p.f)continue
o=!1
if(b)if(!n.ig(s)){a.toString
o=A.aI(q,a,p.b)<0}if(o)continue
return s}return null},
hB(){return this.e6(null,!1)},
ig(a){var s,r,q,p=this.c,o=p.length
if(!(a>=0&&a<o))return A.a(p,a)
s=p[a]
if(s.w)r=(s.z>0?0:s.y)===0||a===0
else r=!0
if(r)return!0
r=a-1
if(!(r>=0&&r<o))return A.a(p,r)
q=p[r]
p=!0
if(q.d!==3)if(q.w)if(s.x===q.x){p=s.z>0?0:s.y
p=p!==(q.z>0?0:q.y)+1}return p},
cI(a,b,c,d){var s,r,q,p,o=this
if(c==null)return!1
s=o.bR(a+o.a.a.a.getUint16(a+2+b*4+2,!1))
r=o.bR(c)
q=o.c
p=o.w
if(!(p>=0&&p<q.length))return A.a(q,p)
p=q[p]
p.cx=B.b.P(r.a-s.a)
p.cy=B.b.P(r.b-s.b)
p.dx=1
q=o.w
p.db=d-q
o.w=q+1
return!0},
cG(a,b,c,d,e){var s,r,q=this.a.a.a
if(b>=q.getUint16(a,!1))return null
s=q.getUint16(c+2+d*4,!1)
if(s>=e)return null
r=q.getUint16(a+2+(b*e+s)*2,!1)
return r===0?null:a+r},
iD(a){var s,r,q,p,o,n,m=this,l=m.a.a.a,k=l.getUint16(a+2,!1),j=m.c,i=m.w
if(!(i>=0&&i<j.length))return A.a(j,i)
s=A.aI(l,a+k,j[i].b)
if(s<0)return!1
r=a+l.getUint16(a+4,!1)
q=m.e6(r,!0)
if(q==null)return!1
if(q>>>0!==q||q>=j.length)return A.a(j,q)
p=A.aI(l,r,j[q].b)
if(p<0)return!1
o=l.getUint16(a+6,!1)
n=a+l.getUint16(a+8,!1)
return m.cI(n,s,m.cG(a+l.getUint16(a+10,!1),p,n,s,o),q)},
iE(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=this,f=g.c,e=g.w
if(!(e>=0&&e<f.length))return A.a(f,e)
s=f[e]
e=g.a.a.a
r=A.aI(e,a+e.getUint16(a+2,!1),s.b)
if(r<0)return!1
q=g.hB()
if(q==null)return!1
p=e.getUint16(a+4,!1)
if(q>>>0!==q||q>=f.length)return A.a(f,q)
o=A.aI(e,a+p,f[q].b)
if(o<0)return!1
n=e.getUint16(a+6,!1)
m=a+e.getUint16(a+8,!1)
l=a+e.getUint16(a+10,!1)
if(o>=e.getUint16(l,!1))return!1
k=l+e.getUint16(l+2+o*2,!1)
j=e.getUint16(k,!1)
if(j===0)return!1
if(q>>>0!==q||q>=f.length)return A.a(f,q)
i=f[q].x
f=!1
if(i!==0)if(i===s.x)f=(s.z>0?0:s.y)>0
if(f){f=s.z>0
if((f?0:s.y)<j)f=f?0:s.y
else f=j
h=f-1}else h=j-1
return g.cI(m,r,g.cG(k,h,m,r,n),q)},
iF(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=this,d=e.c,c=e.w
if(!(c>=0&&c<d.length))return A.a(d,c)
s=d[c]
c=e.a.a.a
r=A.aI(c,a+c.getUint16(a+2,!1),s.b)
if(r<0)return!1
q=e.w
p=e.d
p===$&&A.e()
o=e.he(q,-1,p.b&4294967281)
if(o!=null){if(o>>>0!==o||o>=d.length)return A.a(d,o)
q=d[o].d!==3}else q=!0
if(q)return!1
if(o>>>0!==o||o>=d.length)return A.a(d,o)
n=d[o]
m=s.x
l=n.x
k=s.z>0?0:s.y
j=n.z>0?0:n.y
if(m===l)i=m===0||k===j
else if(!(m>0&&k===0)){d=l>0&&j===0
i=d}else i=!0
if(!i)return!1
h=A.aI(c,a+c.getUint16(a+4,!1),n.b)
if(h<0)return!1
g=c.getUint16(a+6,!1)
f=a+c.getUint16(a+8,!1)
return e.cI(f,r,e.cG(a+c.getUint16(a+10,!1),h,f,r,g),o)}}
A.l_.prototype={
$0(){var s=this.a,r=this.b.a.a.a.getInt16(s.a,!1)
s.a+=2
return r},
$S:10}
A.kZ.prototype={
$0(){var s=this.b,r=this.a,q=s.cR(this.c,s.a.a.a.getUint16(r.a,!1))
r.a+=2
return q},
$S:10}
A.ls.prototype={
gbd(){return!1},
ff(a,b){var s,r=this
switch(a){case 1:s=r.ip(b)
break
case 2:s=r.iJ(b)
break
case 3:s=r.hx(b)
break
case 4:s=r.iy(b)
break
case 5:s=r.cg(b,!1)
break
case 6:s=r.cg(b,!0)
break
case 8:s=r.jg(b)
break
default:s=!1
break}return s},
bZ(a){var s=this.a.a.a,r=s.getUint16(a+2,!1),q=this.c,p=this.w
if(!(p>=0&&p<q.length))return A.a(q,p)
return A.aI(s,a+r,q[p].b)},
d8(a,b,c,d,e){var s
a.b=b
a.f=!0
if(e){a.r=!0
a.w=!1}if(c)a.w=!0
s=this.a.a.y
s===$&&A.e()
if(s!=null&&s.b!=null){a.d=s.h6(b)
a.e=s.kB(b)}else if(d!==0)a.d=d},
bs(a,b){return this.d8(a,b,!1,0,!1)},
jb(a,b,c,d){return this.d8(a,b,!1,c,d)},
ja(a,b,c,d){return this.d8(a,b,c,d,!1)},
ip(a){var s,r,q,p=this,o=p.bZ(a)
if(o<0)return!1
s=p.c
r=p.w
if(!(r>=0&&r<s.length))return A.a(s,r)
q=s[r]
s=p.a.a.a
switch(s.getUint16(a,!1)){case 1:p.bs(q,q.b+s.getInt16(a+4,!1)&65535)
break
case 2:if(o>=s.getUint16(a+4,!1))return!1
p.bs(q,s.getUint16(a+6+o*2,!1))
break
default:return!1}++p.w
return!0},
iJ(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=this,f=g.bZ(a)
if(f<0||f>=g.a.a.a.getUint16(a+4,!1))return!1
s=g.a.a.a
r=a+s.getUint16(a+6+f*2,!1)
q=s.getUint16(r,!1)
p=g.c
o=g.w
if(!(o>=0&&o<p.length))return A.a(p,o)
n=p[o]
if(q===1){g.bs(n,s.getUint16(r+2,!1));++g.w
return!0}if(q===0){B.c.cs(p,o)
return!0}m=n.d===2?1:0
o=n.x===0
l=A.b([],t.c)
for(k=r+2,j=n.a,i=0;i<q;++i){h=new A.bR(j,n.b)
h.c=n.c
h.d=n.d
h.e=n.e
h.f=n.f
h.r=n.r
h.w=n.w
h.x=n.x
h.y=n.y
h.z=n.z
h.Q=n.Q
h.as=n.as
h.at=n.at
h.ax=n.ax
h.ay=n.ay
if(o){h.x=0
h.y=i
h.z=0}g.ja(h,s.getUint16(k+i*2,!1),!0,m)
l.push(h)}s=g.w
B.c.kY(p,s,s+1,l)
g.w+=q
return!0},
hx(a){var s,r,q,p,o=this,n=o.bZ(a)
if(n<0||n>=o.a.a.a.getUint16(a+4,!1))return!1
s=o.a.a.a
r=a+s.getUint16(a+6+n*2,!1)
if(s.getUint16(r,!1)===0)return!1
q=o.c
p=o.w
if(!(p>=0&&p<q.length))return A.a(q,p)
o.bs(q[p],s.getUint16(r+2,!1));++o.w
return!0},
iy(a){var s,r,q,p,o,n,m,l=this,k=l.bZ(a)
if(k<0||k>=l.a.a.a.getUint16(a+4,!1))return!1
s=l.a.a.a
r=a+s.getUint16(a+6+k*2,!1)
for(q=r+2,p=0;p<s.getUint16(r,!1);++p){o=r+s.getUint16(q+p*2,!1)
n=s.getUint16(o+2,!1)
if(n===0)continue
m=l.dD(n,new A.lu(l,o))
if(m==null)continue
l.ix(s.getUint16(o,!1),m.a,m.b)
return!0}return!1},
ix(a1,a2,a3){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=this,a=b.c,a0=B.c.gq(a2)
if(!(a0>=0&&a0<a.length))return A.a(a,a0)
s=a[a0]
a0=s.d
r=a0===1
q=a0===3
for(a0=A.aX(a2,1,null,A.a2(a2).c),p=a0.$ti,a0=new A.ad(a0,a0.gi(0),p.j("ad<a0.E>")),p=p.j("a0.E");a0.k();){o=a0.d
if(o==null)o=p.a(o)
if(o>>>0!==o||o>=a.length)return A.a(a,o)
if(a[o].d!==3){r=!1
q=!1
break}}n=!r&&!q
m=n?b.y++:0
l=s.x
k=s.gdq()
if(n){s.x=m
s.y=0
s.z=a3
if(s.at)s.at=!1}b.jb(s,a1,n?2:0,!0)
j=A.aN(t.S)
for(a0=!n,i=k,h=1;h<a2.length;++h){for(g=a2[h-1]+1,p=i-k;o=a2[h],g<o;++g){if(a0)continue
if(!(g>=0&&g<a.length))return A.a(a,g)
f=a[g]
e=f.z>0?0:f.y
if(e===0)e=k
f.x=m
f.y=p+(e<k?e:k)
f.z=0}if(!(o>=0&&o<a.length))return A.a(a,o)
d=a[o]
l=d.x
k=d.z
k=k>0&&d.d===2?k:1
i+=k
j.A(0,o)}if(!q&&l!==0)for(g=B.c.gF(a2)+1,a0=i-k;p=a.length,g<p;++g){if(!(g>=0))return A.a(a,g)
d=a[g]
if(d.x===l)p=(d.z>0?0:d.y)===0
else p=!0
if(p)break
d.x=m
p=d.z>0?0:d.y
d.y=a0+(p<k?p:k)
d.z=0}a0=A.T(j,j.$ti.c)
B.c.au(a0,new A.lt())
p=a0.length
c=0
for(;c<a0.length;a0.length===p||(0,A.i)(a0),++c)B.c.cs(a,a0[c])
b.w=B.c.gF(a2)+1-j.a},
jg(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=this,f=g.c,e=g.w
if(!(e>=0&&e<f.length))return A.a(f,e)
s=f[e]
e=g.a.a.a
r=A.aI(e,a+e.getUint16(a+2,!1),s.b)
if(r<0)return!1
q=e.getUint16(a+4,!1)
p=a+6
f=p+q*2
o=e.getUint16(f,!1)
n=f+2
m=n+o*2
if(r>=e.getUint16(m,!1))return!1
l=new A.lx(g,a)
k=g.w
for(j=0;j<q;++j,k=i){i=g.bO(k,-1,!0,new A.lv(l,p,j))
if(i==null)return!1}k=g.w
for(j=0;j<o;++j,k=h){h=g.bO(k,1,!0,new A.lw(l,n,j))
if(h==null)return!1}g.bs(s,e.getUint16(m+2+r*2,!1))
return!0}}
A.lu.prototype={
$2(a,b){return a.b===this.a.a.a.a.getUint16(this.b+4+(b-1)*2,!1)},
$S:5}
A.lt.prototype={
$2(a,b){return b-a},
$S:33}
A.lx.prototype={
$2(a,b){var s=this.a.a.a.a
return A.aI(s,this.b+s.getUint16(b,!1),a.b)>=0},
$S:5}
A.lv.prototype={
$1(a){return this.a.$2(a,this.b+this.c*2)},
$S:14}
A.lw.prototype={
$1(a){return this.a.$2(a,this.b+this.c*2)},
$S:14}
A.k6.prototype={
jF(a,b,c){var s,r,q,p,o,n=(b<<16|c)>>>0,m=this.a,l=m.getUint16(a,!1)-1
for(s=a+8,r=0;r<=l;){q=B.a.L(r+l,1)
p=s+q*6
o=m.getUint32(p,!1)
if(n<o)l=q-1
else if(n>o)r=q+1
else return m.getInt16(p+4,!1)}return 0},
jP(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h,g
if(c){s=A.a2(a).j("as<1>")
r=A.T(new A.as(a,s),s.j("a0.E"))}else r=a
for(s=this.b,q=s.length,p=0;p<s.length;s.length===q||(0,A.i)(s),++p){o=s[p]
n=o.a
m=o.b
for(l=0;o=r.length,l<o;){if(!(l>=0))return A.a(r,l)
k=r[l]
if((k.c&b)===0){++l
continue}j=l+1
for(;;){if(!(j<o&&r[j].d===3))break;++j}if(j>=o)break
i=this.jF(n,k.b,r[j].b)
if(i!==0){o=r.length
if(m){if(!(j<o))return A.a(r,j)
r[j].cy=i}else{h=B.a.L(i,1)
g=i-h
if(!(l<o))return A.a(r,l)
r[l].ch+=h
if(!(j<o))return A.a(r,j)
o=r[j]
o.ch+=g
o.cx+=g}}l=j}}}}
A.jp.prototype={
h6(a){var s=this.b
if(s==null)s=0
else s=A.c3(this.a,s,a)
return s},
kB(a){var s=this.c
if(s==null)s=0
else s=A.c3(this.a,s,a)
return s},
ko(a,b){var s,r=this.d
if(r==null||a>=this.a.getUint16(r+2,!1))return!1
s=this.a
return A.aI(s,r+s.getUint32(r+4+a*4,!1),b)>=0}}
A.dj.prototype={}
A.k4.prototype={
kw(a){var s,r,q,p,o,n,m,l,k,j,i,h,g=this.a,f=this.d,e=g.getUint16(f,!1)
for(s=a.length,r=t.t,q=f+2,p=0;p<a.length;a.length===s||(0,A.i)(a),++p){o=a[p]
for(n=0;n<e;++n){m=q+n*6
if(A.aQ(A.b([g.getUint8(m),g.getUint8(m+1),g.getUint8(m+2),g.getUint8(m+3)],r),0,null)!==o)continue
l=f+g.getUint16(m+4,!1)
k=g.getUint16(l,!1)
if(k===0)continue
j=l+k
i=g.getUint16(j+2,!1)
f=i===65535?null:i
s=A.b([],r)
for(r=j+4,q=j+6,h=0;h<g.getUint16(r,!1);++h)s.push(g.getUint16(q+h*2,!1))
return new A.ib(s,f,o)}}return null},
fF(a){return A.qX(this.a,this.e+2+a*6)},
km(a){var s,r,q,p,o,n
for(s=this.a,r=this.e,q=r+2,p=t.t,o=0;o<s.getUint16(r,!1);++o){n=q+o*6
if(A.aQ(A.b([s.getUint8(n),s.getUint8(n+1),s.getUint8(n+2),s.getUint8(n+3)],p),0,null)===a)return!0}return!1},
ka(a,b){var s,r,q,p=this.e,o=this.a,n=p+o.getUint16(p+2+a*6+4,!1),m=this.jx(a,b)
if(m!=null)n=m
p=A.b([],t.t)
for(s=n+2,r=n+4,q=0;q<o.getUint16(s,!1);++q)p.push(o.getUint16(r+q*2,!1))
return p},
jx(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this.r
if(c==null||b.length===0)return null
for(s=this.a,r=c+4,q=b.length,p=c+8,o=0;o<s.getUint32(r,!1);++o){n=p+o*8
m=c+s.getUint32(n,!1)
k=m+2
j=0
for(;;){l=!1
if(!(j<s.getUint16(m,!1))){l=!0
break}i=m+s.getUint32(k+j*4,!1)
if(s.getUint16(i,!1)!==1)break
h=s.getUint16(i+2,!1)
g=h<q?b[h]:0
if(g<s.getInt16(i+4,!1)/16384||g>s.getInt16(i+6,!1)/16384)break;++j}if(!l)continue
f=c+s.getUint32(n+4,!1)
for(r=f+4,q=f+6,e=0;e<s.getUint16(r,!1);++e){d=q+e*6
if(s.getUint16(d,!1)===a)return f+s.getUint32(d+2,!1)}return null}return null},
fN(a){var s=this.w,r=s.h(0,a)
if(r==null){r=new A.k5(this,a).$0()
s.m(0,a,r)
s=r}else s=r
return s}}
A.k5.prototype={
$0(){var s,r,q,p=this.a,o=p.f,n=p.a,m=o+n.getUint16(o+2+this.b*2,!1),l=n.getUint16(m,!1),k=n.getUint16(m+2,!1),j=n.getUint16(m+4,!1),i=A.b([],t.t)
for(p=l===p.c,o=m+6,s=l,r=0;r<j;++r){q=m+n.getUint16(o+r*2,!1)
if(p){s=n.getUint16(q+2,!1)
q+=n.getUint32(q+4,!1)}i.push(q)}return new A.dj(s,k,(k&16)!==0?n.getUint16(o+j*2,!1):0,i)},
$S:88}
A.fP.prototype={}
A.iS.prototype={
kE(a){var s,r,q,p,o,n,m,l,k=this.a,j=k.length,i=new Float64Array(j)
for(s=this.b,r=0;r<k.length;++r){q=k[r]
p=a.h(0,q.a)
if(p==null)p=q.c
o=q.b
n=q.d
m=B.b.E(p,o,n)
p=q.c
if(m<p)l=(m-p)/(p-o)
else l=m>p?(m-p)/(n-p):0
l=B.b.M(l*16384)/16384
if(r<s.length)l=B.b.M(A.wq(s[r],l)*16384)/16384
if(!(r<j))return A.a(i,r)
i[r]=l}return i}}
A.fY.prototype={
gj4(){var s,r,q=this,p=q.c
if(p===$){s=q.b
r=q.a.getUint32(s+2,!1)
q.c!==$&&A.bb()
p=q.c=s+r}return p},
fA(a,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=this
if(a1.length===0||a>=b.a.getUint16(b.b+6,!1))return 0
s=b.b
r=b.a
q=s+r.getUint32(s+8+a*4,!1)
if(a0>=r.getUint16(q,!1))return 0
p=r.getUint16(q+2,!1)
o=(p&32768)!==0
n=p&32767
m=r.getUint16(q+4,!1)
s=m-n
l=o?n*4+s*2:n*2+s
s=q+6
k=s+m*2+a0*l
for(j=0,i=0;i<m;++i){if(i<n){h=o?r.getInt32(k,!1):r.getInt16(k,!1)
k+=o?4:2}else{h=o?r.getInt16(k,!1):r.getInt8(k)
k+=o?2:1}if(h===0)continue
g=r.getUint16(s+i*2,!1)
f=b.gj4()
e=b.d
if(e===$){d=r.getUint16(f,!1)
b.d!==$&&A.bb()
b.d=d
e=d}c=f+4+g*e*6
j+=h*A.vG(a1,new A.jU(b,c),new A.jV(b,c),new A.jW(b,c))}return j}}
A.jU.prototype={
$1(a){return this.a.a.getInt16(this.b+a*6+2,!1)/16384},
$S:4}
A.jV.prototype={
$1(a){return this.a.a.getInt16(this.b+a*6,!1)/16384},
$S:4}
A.jW.prototype={
$1(a){return this.a.a.getInt16(this.b+a*6+4,!1)/16384},
$S:4}
A.j1.prototype={
h(a,b){var s,r,q,p,o,n=this.a,m=this.b,l=n.getUint8(m),k=n.getUint8(m+1),j=l===0,i=m+2,h=j?n.getUint16(i,!1):n.getUint32(i,!1)
j=j?4:6
if(h===0)return new A.f(0,b)
s=Math.min(b,h-1)
r=(B.a.L(k,4)&3)+1
for(m=m+j+s*r,q=0,p=0;p<r;++p)q=(q<<8|n.getUint8(m+p))>>>0
o=(k&15)+1
return new A.f(B.a.c8(q,o),(q&B.a.aq(1,o)-1)>>>0)}}
A.qn.prototype={
$1(a){var s,r
for(s=a+1,r=this.a;s<r.length;++s)if(A.rH(r[s])!==1)return s
return null},
$S:89}
A.qb.prototype={
$2(a,b){var s=this.b,r=this.a
r.b=a*s+b*this.c
r.a=-b*s},
$S:25}
A.qa.prototype={
$2(a,b){var s=this,r=s.b,q=a*r+b*s.c,p=-b*r
r=s.a
s.d.ad(r.b,r.a,q,p)
r.b=q
r.a=p},
$S:25}
A.qc.prototype={
$4(a,a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=h.b,f=h.c,e=a*g+a0*f,d=-a0*g,c=a1*g+a2*f,b=-a2*g
g=h.a
f=g.b-2*e+c
s=g.a-2*d+b
r=Math.max(1,Math.min(32,B.b.am(Math.sqrt(Math.sqrt(f*f+s*s)*2))))
q=g.b
p=g.a
for(f=h.d,o=1;o<=r;++o,p=i,q=j){n=o/r
m=1-n
s=m*m
l=2*m*n
k=n*n
j=s*g.b+l*e+k*c
i=s*g.a+l*d+k*b
f.ad(q,p,j,i)}g.b=c
g.a=b},
$S:90}
A.jz.prototype={
kF(a){var s=B.c.aj(a,"\x01"),r=this.e,q=r.h(0,s)
if(q==null){q=new A.jA(this,a).$0()
r.m(0,s,q)
r=q}else r=q
return r},
gi(a){return this.c.length},
fI(a,b){var s=A.tw(b),r=this.f,q=a*1000+s,p=r.h(0,q)
if(p==null){p=this.c
if(!(a>=0&&a<p.length))return A.a(p,a)
p=p[a].lg(A.h4(["wght",s],t.N,t.i))
r.m(0,q,p)
r=p}else r=p
return r}}
A.jA.prototype={
$0(){var s,r,q,p,o,n,m,l=A.b([],t.t)
for(s=this.b,r=s.length,q=this.a,p=q.c,q=q.d,o=0;o<s.length;s.length===r||(0,A.i)(s),++o){n=A.tv(s[o])
for(m=0;m<p.length;++m){if(!(m<q.length))return A.a(q,m)
if(q[m]===n&&!B.c.t(l,m))l.push(m)}}for(m=0;m<p.length;++m)if(!B.c.t(l,m))l.push(m)
return l},
$S:91}
A.lc.prototype={}
A.nT.prototype={
$2(a,b){var s,r,q,p,o,n,m=t.t,l=A.b([],m),k=A.b([],m)
for(m=this.c,s=this.a,r=s.c,q=this.b,p=r.length,o=a;o<b;++o){if(o>a){l.push(32)
if(!(o<q.length))return A.a(q,o)
n=q[o]-1
if(!(n>=0&&n<p))return A.a(r,n)
k.push(r[n])}if(!(o<m.length))return A.a(m,o)
B.c.v(l,m[o])
if(!(o<q.length))return A.a(q,o)
n=q[o]
if(!(o<m.length))return A.a(m,o)
B.c.v(k,new Uint8Array(r.subarray(n,A.aZ(n,n+m[o].length,p))))}return new A.eO(l,s.b,k)},
$S:92}
A.nS.prototype={
$2(a,b){return a+b},
$S:93}
A.qp.prototype={
$0(){var s=this,r=s.a,q=A.t8(r.a),p=r.a,o=p.length===0?0:B.c.gq(q.b),n=new A.eO(p,o,q.a)
if(!s.c){p=s.d
p=p==1/0||p==-1/0}else p=!0
p=p?A.b([n],t.o):A.yY(s.e,n,s.f,s.r,s.d,s.w)
B.c.v(s.b,p)
r.a=A.b([],t.t)},
$S:0}
A.og.prototype={
$2(a,b){return Math.max(a,b.b)},
$S:94}
A.aV.prototype={}
A.eN.prototype={
B(){var s,r,q,p,o,n,m
for(s=this.a,r=s.length,q=0,p=1,o=0;o<10;++o){n=this.b++
if(!(n<r))return A.a(s,n)
m=s[n]
q+=(m&127)*p
if(m<128)return q
p*=128}throw A.h(B.a4)},
ak(a){var s=this.B(),r=this.b
if(s>this.c-r)throw A.h(B.aM)
return s},
fO(){var s=this,r=s.ak(0),q=s.b,p=q+r
s.b=p
return new A.eN(s.a,q,p)},
V(a,b){var s,r=this
switch(b){case 0:r.B()
break
case 1:r.b+=8
break
case 2:s=r.ak(0)
r.b+=s
break
case 5:r.b+=4
break
default:throw A.h(A.bH("glyph pbf: wire type "+b,null,null))}}}
A.jE.prototype={
du(a){var s=J.wk(a,",")
return this.w.be(s,new A.jF(this,s))},
kN(a){var s,r,q,p
for(s=a.CW,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q].z
if(p.length!==0)this.dG(this.du(p),"a")}},
dG(a,b){var s,r,q,p,o,n,m
for(s=new A.cM(b),r=this.y,q=this.z,p=a<<16,o=!0;s.k();){n=B.a.L(s.d,8)
m=(p|n)>>>0
if(q.t(0,m))continue
if(r.A(0,m))this.bW(a,n,m)
o=!1}return o},
bW(a,b,c){return this.i7(a,b,c)},
i7(a,b,a0){var s=0,r=A.O(t.H),q,p=2,o=[],n=this,m,l,k,j,i,h,g,f,e,d,c
var $async$bW=A.P(function(a1,a2){if(a1===1){o.push(a2)
s=p}for(;;)switch(s){case 0:e=n.r
d=a-512
if(!(d>=0&&d<e.length)){q=A.a(e,d)
s=1
break}d=A.yL(2,e[d],B.G,!1)
e=A.qM(n.b,"{fontstack}",d)
d=b*256
m=A.qM(e,"{range}",""+d+"-"+(d+255))
l=B.ci
p=4
s=7
return A.B(n.a.$1(m),$async$bW)
case 7:k=a2
if(k!=null)l=A.x3(k)
p=2
s=6
break
case 4:p=3
c=o.pop()
j=A.aq(c)
s=6
break
case 3:s=2
break
case 6:for(e=l,d=e.length,h=n.x,g=0;g<e.length;e.length===d||(0,A.i)(e),++g){f=e[g]
h.kP(a,f.a,f)}n.z.A(0,a0)
n.e.$2(a,l)
case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$bW,r)}}
A.jF.prototype={
$0(){var s=this.a.r
s.push(this.b)
return 512+s.length-1},
$S:10}
A.fS.prototype={}
A.bA.prototype={}
A.jG.prototype={
k6(a6,a7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3=this.d.be(a6,new A.jJ()),a4=A.b([],t.eu),a5=a6.a[1]>0
for(s=J.D(a7);s.k();){r=s.gl()
if(a3.H(r))q=a3.h(0,r)
else{q=this.jD(a6,r)
a3.m(0,r,q)}if(q!=null){p=q.a
p=(a5?p*2+1:p)<=1024}else p=!1
if(p)a4.push(new A.f(r,q))}o=A.b([],t.A)
for(s=a4.length,n=0,m=0,l=0,k=0;r=a4.length,k<r;a4.length===s||(0,A.i)(a4),++k){q=a4[k].b
j=q.a
if(a5)j=j*2+1
if(n+j>1024){m+=l+1
n=0
l=0}o.push(new A.f(n,m))
n+=j+1
l=Math.max(l,q.b)}i=Math.max(1,m+l+1)
h=new Uint8Array(1024*i*4)
g=new Float64Array(r*8)
for(s=A.jT(a4,0,t.fY),r=J.D(s.a),s=s.b,p=new A.ca(r,s),f=t.n;p.k();){e=p.c
e=e>=0?new A.f(s+e,r.gl()):A.Z(A.ai())
d=e.a
c=e.b
q=c.b
if(!(d>=0&&d<o.length))return A.a(o,d)
b=o[d]
a=b.a
a0=b.b
A.tx(h,1024,a,a0,q,q.c)
a1=q.d
e=a1==null
if(!e)A.tx(h,1024,a+q.a+1,a0,q,a1)
a2=q.a
e=e?-1:a+a2+1
B.n.bL(g,d*8,A.b([c.a,a,a0,a2,q.b,e,q.e,q.f],f))}return new A.fS(1024,i,h,g)},
iY(c6,c7,c8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1=null,c2=c6.a,c3=c2[3],c4=(c3&7)/8,c5=B.a.L(c3,3)/8
c3=this.b.h(0,c7)
s=c3==null?c1:c3.h(0,c8)
if(s==null||s.c===0)return c1
r=s.c+6
q=s.d+6
if(s.b.length<r*q)return c1
c3=c2[4]
p=(c3>0?c3/16:Math.pow(2,c2[5]/4))/24
o=(s.e-3)*p
n=(-s.f-3)*p
m=Math.floor(c4+o)-c4
l=Math.floor(c5+n)-c5
k=B.b.am(r*p)+2
j=B.b.am(q*p)+2
i=0.105/p
h=(c2[0]/4*1.19/8+0.105)/p
c2=c2[1]
g=(6-c2/4/p)/8
c3=k*j
f=new Uint8Array(c3)
if(c2>0)e=new Uint8Array(c3)
else e=c1
d=new A.jI()
c=new A.jH(r,q,s)
for(c2=e!=null,b=0.75-i,a=0.75+i,a0=0.75+2*h,a1=g-h,a2=g+h,a3=0;a3<j;++a3){a4=(l+a3+0.5-n)/p-0.5
a5=B.b.J(a4)
a6=a4-a5
for(a7=1-a6,a8=a5+1,a9=a3*k,b0=0;b0<k;++b0){b1=(m+b0+0.5-o)/p-0.5
b2=B.b.J(b1)
b3=b1-b2
b4=c.$2(b2,a5)
b5=1-b3
if(typeof b4!=="number")return b4.ap()
b6=b2+1
b7=c.$2(b6,a5)
if(typeof b7!=="number")return b7.ap()
b8=c.$2(b2,a8)
if(typeof b8!=="number")return b8.ap()
b6=c.$2(b6,a8)
if(typeof b6!=="number")return b6.ap()
b9=(b4*b5+b7*b3)*a7+(b8*b5+b6*b3)*a6
b6=a9+b0
b5=d.$3(b,a,b9)
if(typeof b5!=="number")return b5.ap()
b5=B.b.M(b5*255)
if(!(b6>=0&&b6<c3))return A.a(f,b6)
f[b6]=b5
if(c2){c0=d.$3(0.75,a0,b9)
b4=B.b.M(Math.min(d.$3(a1,a2,b9),1-c0)*255)
e.$flags&2&&A.q(e)
if(!(b6<e.length))return A.a(e,b6)
e[b6]=b4}}}return new A.bA(k,j,f,e,m,l)},
eK(a,b,c){var s,r,q,p=(a*10+B.a.u(A.tw(b),100)<<20|c)>>>0,o=this.c
if(o.H(p))return o.h(0,p)
s=this.a.fI(a,b)
r=s.a.r
r===$&&A.e()
q=r.fP(c,s.b)
s=q==null||q.c.length===0?null:q
o.m(0,p,s)
return s},
jD(a,b){var s,r
try{s=this.il(a,b)
return s}catch(r){return null}},
il(a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=B.a.L(a2,20),a0=a2&1048575
if(a>=512)return this.iY(a1,a,a0)
s=a1.a
r=this.eK(a,s[6],a0)
if(r==null)return null
q=Math.pow(2,s[5]/4)
p=this.a.c
if(!(a<p.length))return A.a(p,a)
p=p[a].a.c
p===$&&A.e()
o=q/p
n=A.vr(r,o,s[2]?0.2*o:0)
if(n.b===0)return null
q=A.vh(n).a
m=q[0]
l=q[1]
k=q[2]
j=q[3]
i=s[1]/4
h=s[0]/4
g=Math.ceil(i+h*2+2)
q=g*2
f=B.b.am(k-m+q)
e=B.b.am(j-l+q)
d=A.vm(n,f,e,g-m,g-l)
q=f*e
c=new Uint8Array(q)
for(p=d.length,b=0;b<q;++b){if(!(b<p))return A.a(d,b)
c[b]=B.b.D(d[b]*255+0.5)}s=s[1]>0?A.B0(d,f,e,i,h):null
return new A.bA(f,e,c,s,m-g,l-g)},
kb(a,b,c,d){var s,r=A.b([],t.x)
for(s=J.D(d);s.k();)r.push(this.ia(a,b,c,s.gl()))
return r},
ia(a,b,c,d){var s,r,q,p,o
try{s=this.eK(a,b,d)
if(s==null)q=null
else{p=this.a.c
if(!(a>=0&&a<p.length))return A.a(p,a)
p=p[a].a.c
p===$&&A.e()
q=A.AN(d,s,p,c)}r=q
p=r
if(p==null)p=A.tU(d)
return p}catch(o){p=A.tU(d)
return p}}}
A.jJ.prototype={
$0(){return A.u(t.S,t.bA)},
$S:95}
A.jI.prototype={
$3(a,b,c){var s=B.b.E((c-a)/(b-a),0,1)
return s*s*(3-2*s)},
$S:36}
A.jH.prototype={
$2(a,b){var s,r,q=this
if(a<0||b<0||a>=q.a||b>=q.b)s=0
else{s=q.c.b
r=b*q.a+a
if(!(r>=0&&r<s.length))return A.a(s,r)
r=s[r]/255
s=r}return s},
$S:47}
A.fT.prototype={
ci(a,b){var s,r,q
if(a<0||a>=this.a.length||b<0)return null
s=this.a
if(!(a>=0&&a<s.length))return A.a(s,a)
r=s[a]
q=B.a.L(b,8)
if(r==null||q>=r.length)return null
if(!(q<r.length))return A.a(r,q)
s=r[q]
return s==null?null:s[b&255]},
kP(a,b,c){var s,r,q,p
if(a<0||b<0)return
for(s=this.a;r=s.length,r<=a;)s.push(null)
if(!(a>=0))return A.a(s,a)
q=s[a]
if(q==null){q=A.b([],this.$ti.j("n<p<1?>?>"))
if(!(a<s.length))return A.a(s,a)
s[a]=q}p=B.a.L(b,8)
while(q.length<=p)q.push(null)
s=q[p]
if(s==null){s=A.aa(256,null,!1,this.$ti.j("1?"))
if(!(p<q.length))return A.a(q,p)
q[p]=s}s[b&255]=c}}
A.ni.prototype={}
A.hP.prototype={}
A.hS.prototype={}
A.hT.prototype={}
A.hH.prototype={}
A.ow.prototype={
$1(a){var s,r,q=this.a
if(!(a<q.length))return A.a(q,a)
if(!q[a]){q=this.b
if(!(a<q.length))return A.a(q,a)
q=q[a]
if(q!==32)s=q>=9&&q<=13
else s=!0
r=!0
if(!s)if(q!==133)if(q!==160)if(q!==5760)s=q>=8192&&q<=8202||q===8232||q===8233||q===8239||q===8287||q===12288||q===65279
else s=r
else s=r
else s=r
else s=r
q=!s&&q!==57599}else q=!1
return q},
$S:7}
A.ot.prototype={
$1(a){var s=$.iB(),r=A.G(a)
return s.b.test(r)},
$S:7}
A.ou.prototype={
$1(a){var s=$.iB(),r=A.G(a)
if(!s.b.test(r)){s=$.w7()
s=s.b.test(r)}else s=!0
return s},
$S:7}
A.ov.prototype={
$1(a){var s=$.rZ(),r=A.G(a)
if(!s.b.test(r)){s=$.iB()
s=s.b.test(r)}else s=!0
return s},
$S:7}
A.em.prototype={
p(a){var s=this.c
if(!(s<175))return A.a(B.D,s)
return"ScriptRun("+this.a+".."+this.b+", "+B.D[s]+")"}}
A.lb.prototype={
gi(a){return this.a.length}}
A.hj.prototype={
hb(a6,a7,a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2=this,a3=a2.b,a4=new A.f(a8,a7),a5=a3.h(0,a4)
if(a5==null){a5=A.yy(a2.a,a8,a7)
a3.m(0,a4,a5)}if(a7){a3=A.b([],t.t)
for(a4=a6.length,s=a2.a.a,r=0;r<a6.length;a6.length===a4||(0,A.i)(a6),++r){q=a6[r]
p=A.f9(B.N,2,q)
if(p<0)o=q
else{n=p+1
if(!(n<856))return A.a(B.N,n)
o=B.N[n]}n=!1
if(o!==q){n=s.x
n===$&&A.e()
n=n.ag(o)!==0}if(n)a3.push(o)
else a3.push(q)}m=a3}else m=a6
a3=a2.a
a4=a5.a
l=A.Bp(a3,m,a4)
for(s=l.length,n=a3.a,r=0;r<l.length;l.length===s||(0,A.i)(l),++r){k=l[r]
k.c=1
if(a7){j=k.a
p=A.f9(B.N,2,j)
if(p<0)i=j
else{h=p+1
if(!(h<856))return A.a(B.N,h)
i=B.N[h]}if(i!==j){h=n.x
h===$&&A.e()
h=h.ag(i)===0}else h=!1
if(h){h=k.c
g=a5.c
g===$&&A.e()
k.c=(h|g)>>>0}}}if(a4){a4=a5.d
a4===$&&A.e()
A.y0(l,a4)}a4=n.y
a4===$&&A.e()
for(s=l.length,h=a4!=null,r=0;r<l.length;l.length===s||(0,A.i)(l),++r){k=l[r]
if(h&&a4.b!=null){g=k.b
f=a4.b
if(f==null)g=0
else{e=a4.a
g=A.c3(e,f,g)}k.d=g
g=k.b
f=a4.c
if(f==null)g=0
else{e=a4.a
g=A.c3(e,f,g)}k.e=g}else k.d=k.at&&!k.Q?3:1}a4=n.z
a4===$&&A.e()
if(a4!=null){d=new A.ls(a3,a4,l)
a4=a5.e
a4===$&&A.e()
s=a4.length
r=0
for(;r<a4.length;a4.length===s||(0,A.i)(a4),++r)for(h=B.c.gn(a4[r]);h.k();){g=h.gl()
d.fe(g.a,g.b,g.c,g.d)}}B.c.kU(l,new A.ld())
for(a4=l.length,r=0;r<l.length;l.length===a4||(0,A.i)(l),++r){k=l[r]
s=a3.b9(k.b)
k.ch=s
if(k.ay)k.ch=A.AL(a3,k.a,s)}a4=n.Q
a4===$&&A.e()
s=a4==null
c=!s
if(c){d=new A.kY(a7,a3,a4,l)
h=a5.f
h===$&&A.e()
g=h.length
r=0
for(;r<h.length;h.length===g||(0,A.i)(h),++r){b=h[r]
d.fe(b.a,b.b,b.c,b.d)}}n=n.as
n===$&&A.e()
if(n!=null)a=!c||!a4.km("kern")
else a=!1
if(a)n.jP(l,1,a7)
if(s)a0=!a||!n.c
else a0=!1
for(a4=l.length,s=!a7,r=0;r<a4;++r){k=l[r]
if(k.d!==3)continue
if(a0&&s)k.cx=k.cx-k.ch
k.CW=k.ch=0}A.xK(l,a7)
if(a0)A.Bt(a3,l,a7)
a1=l.length
a3=new Int32Array(a1)
a4=new Float64Array(a1)
s=new Float64Array(a1)
n=new Float64Array(a1)
for(h=a1-1,p=0;p<a1;++p){g=a7?h-p:p
if(!(g>=0))return A.a(l,g)
k=l[g]
a3[p]=k.b
a4[p]=k.ch
s[p]=k.cx
n[p]=k.cy}return new A.lb(a3,a4,s,n)}}
A.ld.prototype={
$1(a){return a.Q&&!a.f},
$S:14}
A.bZ.prototype={}
A.c_.prototype={}
A.i5.prototype={
hp(a,b,c,d){var s,r,q,p,o,n,m,l,k=this,j=A.b([],t.ha)
d.a=0
s=new A.ng(d,j)
s.$1("rvrn");++d.a
if(c){s.$1("rtla")
s.$2$global("rtlm",!1)}else{s.$1("ltra")
s.$1("ltrm")}if(k.a){s.$1("stch");++d.a
s.$2$manualZwj("ccmp",!0)
s.$2$manualZwj("locl",!0)
r=++d.a
for(q=0;q<7;++q){s.$2$global(B.aP[q],!1)
r=++d.a}d.a=r+1
s.$2$manualZwj("rlig",!0)
if(!(b<175))return A.a(B.D,b)
if(B.D[b]==="Arab")++d.a
s.$2$manualZwj("rclt",!0)
s.$2$manualZwj("calt",!0);++d.a
s.$1("mset")}for(q=0;q<14;++q)s.$1(B.c8[q])
for(r=j.length,p=2,q=0;q<r;++q){o=j[q]
if(o.c)o.e=1
else{o.e=p
p=p<<1>>>0}}r=A.uw(j,"rtlm")
k.c!==$&&A.an()
k.c=r
r=A.b([0],t.t)
for(q=0;q<7;++q)r.push(A.uw(j,B.aP[q]))
k.d!==$&&A.an()
k.d=r
n=A.Br(b)
r=a.a
m=r.z
m===$&&A.e()
r=r.Q
r===$&&A.e()
l=d.a
m=m==null?B.co:A.uv(m,n,j,a.b,l+1)
k.e!==$&&A.an()
k.e=m
r=r==null?B.cp:B.c.gq(A.uv(r,n,j,a.b,1))
k.f!==$&&A.an()
k.f=r}}
A.ng.prototype={
$3$global$manualZwj(a,b,c){var s=this.b
if(B.c.aa(s,new A.nh(a)))return
s.push(new A.bZ(a,this.a.a,b,c))},
$1(a){return this.$3$global$manualZwj(a,!0,!1)},
$2$global(a,b){return this.$3$global$manualZwj(a,b,!1)},
$2$manualZwj(a,b){return this.$3$global$manualZwj(a,!0,b)},
$S:97}
A.nh.prototype={
$1(a){return a.a===this.a},
$S:48}
A.na.prototype={
$4(a,b,c,d){var s,r,q,p,o,n,m,l,k,j=this
for(s=j.a,r=s.ka(a,j.b),q=r.length,p=j.d===1,o=j.c,n=s.a,s=s.f,m=0;m<r.length;r.length===q||(0,A.i)(r),++m){l=r[m]
if(l>=n.getUint16(s,!1))continue
k=p?0:b
if(!(k<o.length))return A.a(o,k)
o[k].push(new A.c_(l,c,d,!0))}},
$S:149}
A.nb.prototype={
$1(a){return a.a===this.a},
$S:48}
A.nc.prototype={
$0(){return new A.bZ(this.a,0,!0,!1)},
$S:100}
A.nd.prototype={
$1(a){return this.a.fF(a)===this.b.a},
$S:7}
A.ne.prototype={
$0(){return-1},
$S:10}
A.nf.prototype={
$2(a,b){return a.a-b.a},
$S:101}
A.a6.prototype={
av(){return"BidiClass."+this.b}}
A.fk.prototype={
hh(a,b,c){var s=this,r=s.c9().fq(new A.iP())
s.d!==$&&A.an()
s.d=r
A.hx(B.br,new A.iQ(s))},
e2(a,b,c,d){var s=this.CW,r=s.h(0,a)
if(r==null){r=new A.b4(new A.A($.E,t.j2),t.cc)
s.m(0,a,r)
s=r}else s=r
return A.wZ(A.b([s.a.cu(new A.iK(c,d),d),b.$0()],d.j("n<a_<0>>")),d)},
hw(a,b,c){return this.e2(a,b,null,c)},
c9(){var s=0,r=A.O(t.y),q,p=this,o,n,m,l,k,j,i,h
var $async$c9=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:i=p.a
h=A.dA(i.h(0,"document"))
s=h==null?3:4
break
case 3:i=i.h(0,"style")
i.toString
A.af(i)
s=5
return A.B(p.hw(i,new A.iL(p,i),t.N),$async$c9)
case 5:h=b
case 4:o=A.AD(t.lb.a(B.p.cm(h,null)))
n=A.uc(o,null,0).ft()
i=n.cx
m=B.c.kp(i,new A.iM())
if(m<0){q=!1
s=1
break}if(!(m<i.length)){q=A.a(i,m)
s=1
break}l=t.lD.a(i[m])
if(p.ch){q=!1
s=1
break}i=l.f
if(i==null)i=""
k=A.y6(o)
j=n.db
p.e!==$&&A.an()
p.e=new A.hG(i,B.fh,new A.ht(k,null,j,null,null),m,null,!0)
k=[k,null,j,null,null]
j=p.f
A.dH([i,null,"vmap",B.Y,null,k,m,null,!0],p.ghy(),new A.b5(j,A.C(j).j("b5<1>")))
p.c2(n,m,l).fq(new A.iN())
q=!0
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$c9,r)},
c2(a,b,c){return this.iU(a,b,c)},
iU(b2,b3,b4){var s=0,r=A.O(t.H),q,p=this,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1
var $async$c2=A.P(function(b5,b6){if(b5===1)return A.K(b6,r)
for(;;)switch(s){case 0:b0=b4.f
b1=b4.b
s=b0==null?3:4
break
case 3:o=b4.e
o.toString
s=5
return A.B(p.e2(o,new A.iI(p,o),new A.iJ(o),t.mJ),$async$c2)
case 5:n=b6
b0=n.c
m=n.b
b1=m==null?b1:m
if(p.ch||p.ax!=null){s=1
break}p.f.A(0,[0,"template",b0])
case 4:p.ax=b0
if(p.ay){s=1
break}l=b1==null?22:b1
o=p.a
k=o.h(0,"lat")
k.toString
A.a1(k)
j=o.h(0,"lng")
j.toString
A.a1(j)
i=o.h(0,"zoom")
i.toString
A.a1(i)
h=o.h(0,"bearing")
h.toString
A.a1(h)
g=o.h(0,"pitch")
g.toString
A.a1(g)
f=o.h(0,"width")
f.toString
A.a1(f)
e=o.h(0,"height")
e.toString
A.a1(e)
j=(j+180)/360
d=A.qR(k)
g=B.b.E(g,0,85)
c=new A.kv(j,d,i,h,g,0,0.6435011087932844,f,e,new A.fJ(0,0,0,0),k)
b=h*3.141592653589793/180
c.k1=Math.cos(0)
c.k2=Math.sin(0)
a=g*3.141592653589793/180
c.cy=Math.cos(b)
c.db=Math.sin(b)
c.dx=Math.cos(a)
h=Math.sin(a)
c.dy=h
i=c.CW=512*Math.pow(2,i)
k=0.5/Math.tan(0.3217505543966422)*e
c.cx=k
c.fr=h/k
c.fx=j*i
c.fy=d*i
c.go=B.b.E((0+f)/2,0,f)
c.id=B.b.E((0+e)/2,0,e)
a0=Math.max(l,18)
f=o.h(0,"index")
f.toString
A.a1(f)
o=o.h(0,"of")
o.toString
a1=B.b.D(A.a1(o))
a2=b2.b!=null
o=a2?e:0
o=c.jY(o,a0,b2.gfp().t(0,b3)?B.b.E((15-(89.25-g-18.43494882292201))/15,0,1)*500:0,a2)
k=o.length
j=p.w
i=p.f
h=p.Q
a3=0
a4=0
for(;a4<o.length;o.length===k||(0,A.i)(o),++a4){g=o[a4].a
e=g[4]
a5=B.a.a8(1,e)
d=g[3]
if(d<0||d>=a5)continue
a6=B.a.N(g[2],a5)
a7=new A.bh(e,a6,d,e>=a0?g[1]:0)
a8=Math.max(0,e-l)
if(B.a.N(B.a.bM(a6,a8)+B.a.bM(d,a8),a1)!==f||!h.A(0,a7))continue;--a3
j.m(0,a3,a7)
g=new A.d6(B.ad,a7,l,a3).ao()
e=i.b
if(e>=4)A.Z(i.bS())
if((e&1)!==0)i.bw(g)
else if((e&3)===0){e=i.bV()
g=new A.cU(g)
a9=e.c
if(a9==null)e.b=e.c=g
else{a9.saZ(g)
e.c=g}}}case 1:return A.L(q,r)}})
return A.M($async$c2,r)},
bQ(a){return this.i6(a)},
i6(a){var s=0,r=A.O(t.H),q,p=this,o,n
var $async$bQ=A.P(function(b,c){if(b===1)return A.K(c,r)
for(;;)switch(s){case 0:s=3
return A.B(p.r.cz(a,B.Y).aB(new A.iG(),new A.iH(),t.oc),$async$bQ)
case 3:n=c
if(p.ch){s=1
break}o=(n==null?null:n.a)===200?n.b:null
p.f.A(0,[0,"fetched",a,o])
case 1:return A.L(q,r)}})
return A.M($async$bQ,r)},
hz(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=this,e=null,d=a.length
if(0>=d)return A.a(a,0)
s=a[0]
if(!A.b9(s))return f.b.$1(a)
if(1>=d)return A.a(a,1)
if(J.j(a[1],"fetch")){if(2>=a.length)return A.a(a,2)
d=a[2]
d.toString
A.af(d)
f.bQ(d)
if(f.ay)f.b.$1(a)
else f.at.push(d)
return}if(1>=a.length)return A.a(a,1)
if(J.j(a[1],"labels")){if(2>=a.length)return A.a(a,2)
d=a[2]
d.toString
t.j.a(d)
r=J.l(d)
q=e
p=e
o=e
n=e
m=!1
if(r.gi(d)===5){l=r.h(d,0)
if(A.b9(l)){A.H(l)
k=r.h(d,1)
if(A.b9(k)){A.H(k)
j=r.h(d,2)
if(A.b9(j)){A.H(j)
i=r.h(d,3)
d=A.b9(i)
if(d){A.H(i)
n=i}o=j}else d=m
p=k}else d=m
q=l}else d=m}else d=m
if(!d)throw A.h(A.aW("Pattern matching error"))
h=new A.bh(q,p,o,n)
if(f.Q.t(0,h)&&!f.as.t(0,h)){f.y.m(0,h,a)
return}}if(s>=0)return f.b.$1(a)
d=f.w.U(0,s)
d.toString
g=f.z.U(0,d)
s=f.Q
if(!s.t(0,d)&&g==null)return
if(1>=a.length)return A.a(a,1)
if(!J.j(a[1],"built")){s.U(0,d)
if(g!=null)f.f.A(0,g.ao())
return}f.x.m(0,d,a)
if(g!=null)f.es(d,g.a)},
es(a,b){var s,r,q,p=this
p.as.A(0,a)
s=[b]
r=p.x.U(0,a)
r.toString
B.c.v(s,J.ct(r,1))
r=p.b
r.$1(s)
q=p.y.U(0,a)
if(q!=null)r.$1(q)},
eV(){this.ch=!0
this.f.aV()},
cf(a){return this.jN(a)},
jN(a){var s=0,r=A.O(t.y),q,p=this,o,n,m,l,k,j,i
var $async$cf=A.P(function(b,c){if(b===1)return A.K(c,r)
for(;;)switch(s){case 0:i=p.d
i===$&&A.e()
s=3
return A.B(i.fW(B.aL,new A.iO()),$async$cf)
case 3:if(!c){p.eV()
q=!1
s=1
break}o=A.rd(a)
i=o.c
i.toString
n=p.e
n===$&&A.e()
m=n.c
m.toString
l=!1
if(o.f){k=o.b.d
if(k.gC(k))if(o.d===n.d){n=o.a
if(n.length!==0){l=p.ax
n=l==null||n===l}else n=!0
i=n&&i.c===m.c&&A.rS(i.b,m.b)&&A.rS(i.d,m.d)&&A.rS(i.e,m.e)&&A.iu(i.a,m.a)}else i=l
else i=l}else i=l
p.ay=i
if(!i){p.eV()
q=!1
s=1
break}i=o.a
if(i.length!==0)p.fa(i)
for(i=p.at,n=i.length,m=p.b,j=0;j<i.length;i.length===n||(0,A.i)(i),++j)m.$1([0,"fetch",i[j]])
q=!0
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$cf,r)},
fa(a){var s,r,q,p,o,n=this,m=n.ax,l=m!=null&&m!==a
n.ax=a
m=n.f
m.A(0,[0,"template",a])
if(!l)return
n.Q.S(0)
n.x.S(0)
n.y.S(0)
for(s=n.z,r=new A.bP(s,s.r,s.e);r.k();){q=r.d.ao()
p=m.b
if(p>=4)A.Z(m.bS())
if((p&1)!==0)m.bw(q)
else if((p&3)===0){p=m.bV()
q=new A.cU(q)
o=p.c
if(o==null)p.b=p.c=q
else{o.saZ(q)
p.c=q}}}s.S(0)},
jR(a){var s,r,q,p,o=this
a.toString
t.W.a(a)
s=J.l(a)
if(J.j(s.h(a,1),"template")){s=s.h(a,2)
s.toString
return o.fa(A.af(s))}if(J.j(s.h(a,1),"build")){r=t.mm.a(A.rc(a))
q=r.c
p=r.b
if((p===B.ad||p===B.ae)&&o.Q.t(0,q)&&!o.as.t(0,q)){if(o.x.H(q))return o.es(q,r.a)
o.z.m(0,q,r)
return}}o.f.A(0,a)}}
A.iP.prototype={
$1(a){return!1},
$S:8}
A.iQ.prototype={
$0(){var s=this.a
s.Q.S(0)
s.x.S(0)
s.y.S(0)},
$S:0}
A.iK.prototype={
$1(a){var s=this.a
s=s==null?null:s.$1(a)
return s==null?this.b.a(a):s},
$S(){return this.b.j("0(o)")}}
A.iL.prototype={
$0(){var s=0,r=A.O(t.N),q,p=this,o,n
var $async$$0=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:o=p.b
n=B.G
s=3
return A.B(p.a.r.cz(o,B.Y),$async$$0)
case 3:q=n.cl(b.cq(o))
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$$0,r)},
$S:102}
A.iM.prototype={
$1(a){return a instanceof A.cj},
$S:103}
A.iN.prototype={
$1(a){},
$S:12}
A.iI.prototype={
$0(){return A.qA(this.a.r,this.b,B.Y)},
$S:104}
A.iJ.prototype={
$1(a){return A.vB(this.a,a)},
$S:105}
A.iG.prototype={
$1(a){return a},
$S:106}
A.iH.prototype={
$1(a){return null},
$S:12}
A.iO.prototype={
$0(){return!1},
$S:107}
A.iU.prototype={}
A.ft.prototype={}
A.bn.prototype={}
A.c7.prototype={
kv(a,b,c,d){var s,r,q,p,o,n,m=1/B.a.a8(1,a),l=b*m,k=c*m
for(s=this.c,r="r|"+a+"/"+b+"/"+c+"|",q=0;q<s.length;++q){p=s[q]
o=p.f!=null||p.y||p.c.length===0
n=""+p.a
p.z=o?r+n+"|"+q:"p|"+n+"|"+p.c+"|"+B.b.J((l+p.d/4096*m)*d)+"|"+B.b.J((k+p.e/4096*m)*d)}},
cv(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=this,e=null,d=t.D,c=A.b([],d)
for(s=f.b,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
o=p.b
n=[p.a,A.aA(o.a)]
m=o.b
if(m!=null)n.push(A.aA(m))
else n.push(e)
n.push(A.aA(o.c))
l=o.d
if(l!=null)n.push(A.aA(l))
else n.push(e)
n.push(p.c)
k=o.e
if(k!=null)n.push(A.aA(k))
else n.push(e)
c.push(n)}s=A.b([],d)
for(r=f.c,o=r.length,n=t.g2,q=0;q<r.length;r.length===o||(0,A.i)(r),++q){j=r[q]
i=[j.a,j.b,j.c,j.d,j.e,j.f,j.r,j.w,j.y,j.z,j.x,j.Q]
h=j.as
if(h!=null)i.push(A.b([h.e,h.f,h.r,h.d.length],n))
else i.push(e)
s.push(i)}d=A.b([],d)
for(r=f.d,o=r.length,q=0;q<r.length;r.length===o||(0,A.i)(r),++q){g=r[q]
n=g.r
d.push([g.x,A.aA(g.y),A.aA(g.z),A.aA(g.Q),A.aA(g.as),A.aA(g.a),A.aA(g.b),A.aA(n.a),A.aA(n.b),A.aA(n.c),A.aA(n.d),g.w,g.e,g.f])}r=f.im()
o=f.a
o=o==null?e:o.cv()
return[c,s,d,r,o,f.e,f.f]},
im(){var s,r,q,p,o,n,m,l
for(s=this.c,r=s.length,q=0,p=0;p<r;++p){o=s[p].as
o=o==null?null:o.d.length
q+=o==null?0:o}if(q===0)return null
n=new Float32Array(q)
for(m=0,p=0;p<s.length;s.length===r||(0,A.i)(s),++p){o=s[p].as
l=o==null?null:o.d
if(l==null)continue
B.Z.bL(n,m,l)
m+=l.length}return A.aA(n)}}
A.j_.prototype={}
A.io.prototype={
gkz(a){var s=this.b
s===$&&A.e()
return s},
gkS(a){var s=this.c
s===$&&A.e()
return s},
kA(a,b){return this.gkz(this).$1(b)},
kT(a,b){return this.gkS(this).$1(b)}}
A.bG.prototype={}
A.kV.prototype={
hi(a,b){var s,r=this,q=r.a.b,p=q+2,o=A.aa(p,B.aa,!1,t.kp)
r.b!==$&&A.an()
r.b=o
s=q+1
if(!(s>=0&&s<p))return A.a(o,s)
o[s]=a
for(;q>=0;--q){s=q+1
if(!(s<p))return A.a(o,s)
s=r.ii(o[s],q)
if(!(q<p))return A.a(o,q)
o[q]=s}},
fs(a){var s=this.f.h(0,a)
s=s==null?null:s.e
return s==null?B.aa:s},
ky(a,b,c){var s={},r=A.b([],t.r)
s.a=0
B.c.Y(this.fs(a),new A.kX(s,r,b,c))
return r},
fc(a,b){var s,r=a.d
if(J.j(r.h(0,"cluster"),!0))return r.h(0,b.a)
s=this.d
s.b=r
return b.kA(0,s)},
jz(a,b){var s,r,q,p,o,n,m,l,k,j,i=this,h=t.N,g=t.X,f=A.u(h,g)
for(s=i.c,r=s.length,q=i.d,p=0;p<s.length;s.length===r||(0,A.i)(s),++p){o=s[p]
n=i.fc(a,o)
for(m=b.length,l=o.a,k=0;k<b.length;b.length===m||(0,A.i)(b),++k){j=i.fc(b[k],o)
q.f=n
q.b=A.h4([l,j],h,g)
n=o.kT(0,q)}f.m(0,l,n)}return f},
ii(b4,b5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9=this,b0=a9.a,b1=b0.a/(512*B.a.a8(1,b5)),b2=A.u(t.S,t.J),b3=new A.kW(b1)
for(s=t.t,r=0;q=b4.length,r<q;++r){q=b4[r]
q=b3.$2(q.a,q.b)
p=b2.h(0,q)
if(p==null){p=A.b([],s)
b2.m(0,q,p)
q=p}else q=p
q.push(r)}o=new Uint8Array(q)
p=t.r
n=A.b([],p)
m=A.b([],s)
for(s=a9.c,l=a9.f,k=t.N,j=t.X,i=b1*b1,b0=b0.c,r=0;r<b4.length;++r){if(!(r<q))return A.a(o,r)
if(o[r]!==0)continue
h=b4[r]
B.c.S(m)
g=h.c
for(f=h.a,e=h.b,d=g,c=-1;c<=1;++c)for(b=e+c*b1,a=-1;a<=1;++a){a0=b2.h(0,b3.$2(f+a*b1,b))
if(a0==null)continue
for(a1=a0.length,a2=0;a2<a0.length;a0.length===a1||(0,A.i)(a0),++a2){a3=a0[a2]
if(a3!==r){if(!(a3>=0&&a3<q))return A.a(o,a3)
a4=o[a3]!==0}else a4=!0
if(a4)continue
if(!(a3>=0&&a3<b4.length))return A.a(b4,a3)
a4=b4[a3]
a5=a4.a-f
a6=a4.b-e
if(a5*a5+a6*a6>i)continue
m.push(a3)
if(!(a3<b4.length))return A.a(b4,a3)
d+=b4[a3].c}}o[r]=1
b=m.length
if(b===0||d<b0){n.push(h)
continue}a7=f*g
a8=e*g
for(f=b4.length,a2=0;a2<b;++a2){a3=m[a2]
if(!(a3>=0&&a3<q))return A.a(o,a3)
o[a3]=1
if(!(a3<f))return A.a(b4,a3)
e=b4[a3]
a1=e.c
a7+=e.a*a1
a8+=e.b*a1}f=a9.e++
e=A.u(k,j)
if(s.length===0)b=null
else{b=A.b([],p)
for(a1=m.length,a2=0;a2<m.length;m.length===a1||(0,A.i)(m),++a2){a3=m[a2]
if(!(a3>=0&&a3<b4.length))return A.a(b4,a3)
b.push(b4[a3])}b=a9.jz(h,b)}if(b!=null)e.v(0,b)
e.m(0,"$id",f)
e.m(0,"cluster",!0)
e.m(0,"cluster_id",f)
e.m(0,"point_count",d)
if(d>=1e4)b=""+B.b.M(d/1000)+"k"
else b=d>=1000?A.r(B.b.M(d/100)/10)+"k":d
e.m(0,"point_count_abbreviated",b)
e=new A.bG(a7/d,a8/d,d,e)
d=A.b([h],p)
for(b=m.length,a2=0;a2<m.length;m.length===b||(0,A.i)(m),++a2){a3=m[a2]
if(!(a3>=0&&a3<b4.length))return A.a(b4,a3)
d.push(b4[a3])}e.e=d
e.f=b5
l.m(0,f,e)
n.push(e)}return n}}
A.kX.prototype={
$1(a){var s,r=this,q=r.b
if(q.length>=r.c)return
s=a.e
if(s!=null)B.c.Y(s,r)
else if(r.a.a++>=r.d)q.push(a)},
$S:108}
A.kW.prototype={
$2(a,b){var s=this.a
return B.b.J(a/s)*67108864+B.b.J(b/s)},
$S:109}
A.j0.prototype={
cL(a2,a3,a4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=this.a,a0=a2*4,a1=a.length
if(!(a0<a1))return A.a(a,a0)
s=a[a0]
r=a0+1
if(!(r<a1))return A.a(a,r)
q=a[r]
r=a0+2
if(!(r<a1))return A.a(a,r)
p=a[r]
a0+=3
if(!(a0<a1))return A.a(a,a0)
o=a[a0]
if(p<s){a=[p,o,s,q]
s=a[0]
q=a[1]
p=a[2]
o=a[3]}n=A.tf(s-a3)
m=A.tf(p+a3)
a=p>s
l=a?(o-q)/(p-s):0
for(a0=a4.$flags|0,a1=m>n,k=n,j=0;k<=m;++k){if(a1&&a){i=k===n?s:(k-8)*64-a3
h=k===m?p:(k-8+1)*64+a3
g=q+l*(Math.max(i,s)-s)
f=q+l*(Math.min(h,p)-s)}else{f=o
g=q}e=B.a.E(B.b.J((Math.min(g,f)-a3)/64),-8,71)+8
d=B.a.E(B.b.J((Math.max(g,f)+a3)/64),-8,71)+8
for(r=k*80,c=e;c<=d;++c,j=b){b=j+1
a0&2&&A.q(a4)
if(!(j>=0&&j<6400))return A.a(a4,j)
a4[j]=r+c}}return j},
kI(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3=this,c4=c3.a,c5=c4.length,c6=c5/4|0,c7=new Float64Array(c6),c8=new Int32Array(6400),c9=new Int32Array(6401)
for(s=c3.d,r=c3.c,q=r.length,p=c3.b,o=p.length,n=0;n<c6;++n){m=n*4
l=m+2
if(!(l<c5))return A.a(c4,l)
l=c4[l]
if(!(m<c5))return A.a(c4,m)
k=l-c4[m]
l=m+3
if(!(l<c5))return A.a(c4,l)
l=c4[l];++m
if(!(m<c5))return A.a(c4,m)
j=l-c4[m]
m=Math.sqrt(k*k+j*j)
if(!(n<q))return A.a(r,n)
l=r[n]
if(!(n<o))return A.a(p,n)
c7[n]=m*(l-p[n])
if(c7[n]<=0)continue
i=c3.cL(n,s,c8)
for(h=0;h<i;++h){if(!(h<6400))return A.a(c8,h)
m=c8[h]+1
if(!(m>=0&&m<6401))return A.a(c9,m)
c9[m]=c9[m]+1}}for(g=0;g<6400;g=f){f=g+1
c9[f]=c9[f]+c9[g]}m=B.B.gF(c9)
e=new Int32Array(m)
l=new Int32Array(A.N(c9))
d=l.BYTES_PER_ELEMENT
c=A.av(0,6400,B.a.O(l.byteLength,d))*d
if(B.a.N(c,4)!==0)A.Z(A.aG(u.a,null))
b=J.we(B.B.gaJ(l),l.byteOffset+0*d,B.a.u(c,4))
for(l=b.length,a=b.$flags|0,n=0;n<c6;++n){if(c7[n]<=0)continue
i=c3.cL(n,s,c8)
for(h=0;h<i;++h){if(!(h<6400))return A.a(c8,h)
a0=c8[h]
if(!(a0>=0&&a0<l))return A.a(b,a0)
a1=b[a0]
a&2&&A.q(b)
b[a0]=a1+1
if(!(a1>=0&&a1<m))return A.a(e,a1)
e[a1]=n}}a2=new A.ac(new Float64Array(c6*5))
a3=new Int32Array(c6)
B.B.a7(a3,0,c6,-1)
for(s=t.a3,n=0;n<c6;++n){if(c7[n]<=0)continue
l=n*4
if(!(l<c5))return A.a(c4,l)
a4=c4[l]
a=l+1
if(!(a<c5))return A.a(c4,a)
a5=c4[a]
a=l+2
if(!(a<c5))return A.a(c4,a)
a6=c4[a]-a4
l+=3
if(!(l<c5))return A.a(c4,l)
a7=c4[l]-a5
i=c3.cL(n,0,c8)
for(a8=null,h=0;h<i;++h){if(!(h<6400))return A.a(c8,h)
a9=c8[h]
if(!(a9>=0&&a9<6401))return A.a(c9,a9)
b0=c9[a9]
l=a9+1
if(!(l<6401))return A.a(c9,l)
for(;b0<c9[l];++b0){if(!(b0>=0&&b0<m))return A.a(e,b0)
b1=e[b0]
if(!(b1>=0&&b1<c6))return A.a(a3,b1)
if(a3[b1]===n||b1===n)continue
a3[b1]=n
if(!(b1<c6))return A.a(c7,b1)
a=c7[b1]
a0=c7[n]
if(!(a<a0))a=a===a0&&b1>n
else a=!0
if(a)continue
if(!(b1<o))return A.a(p,b1)
a=p[b1]
if(!(n<q))return A.a(r,n)
if(!(a>=r[n])){if(!(b1<q))return A.a(r,b1)
a=r[b1]
if(!(n<o))return A.a(p,n)
a=a<=p[n]}else a=!0
if(a)continue
a=b1*4
if(!(a>=0&&a<c5))return A.a(c4,a)
b2=c4[a]
a0=a+1
if(!(a0<c5))return A.a(c4,a0)
b3=c4[a0]
a0=a+2
if(!(a0<c5))return A.a(c4,a0)
b4=c4[a0]-b2
a+=3
if(!(a<c5))return A.a(c4,a)
b5=c4[a]-b3
b6=a6*b4+a7*b5
if(b6<=0||Math.abs(a6*b5-a7*b4)>b6)continue
b7=c3.hW(n,b1)
if(b7==null)continue
a=A.b([],s)
if(a8==null){if(!(n<o))return A.a(p,n)
a0=A.b([new A.aL([0,1,p[n],r[n]])],s)}else a0=a8
a1=a0.length
b8=0
for(;b8<a0.length;a0.length===a1||(0,A.i)(a0),++b8)B.c.v(a,c3.fd(a0[b8],b7,b1))
a8=a}}l=a8==null
a=!1
if(l)if(a4>=0&&a4<=4096&&a5>=0&&a5<=4096){a=a4+a6
a0=a5+a7
a=a>=0&&a<=4096&&a0>=0&&a0<=4096}if(a){if(!(n<o))return A.a(p,n)
a2.ad(n,0,1,p[n])
if(!(n<q))return A.a(r,n)
a2.A(0,r[n])
continue}if(l){if(!(n<o))return A.a(p,n)
l=p[n]
if(!(n<q))return A.a(r,n)
l=A.b([new A.aL([0,1,l,r[n]])],s)}else l=a8
a=l.length
b8=0
for(;b8<l.length;l.length===a||(0,A.i)(l),++b8){a0=l[b8].a
b9=a0[0]
c0=a0[1]
c1=a0[2]
c2=a0[3]
for(a0=new A.dz(c3.e5(n,b9,c0).a());a0.k();){a1=a0.b
a2.ad(n,a1.a,a1.b,c1)
a2.A(0,c2)}}}return B.n.I(a2.a,0,a2.b)},
e5(a,b,c){return new A.b7(this.hA(a,b,c),t.m0)},
hA(a,b,c){var s=this
return function(){var r=a,q=b,p=c
var o=0,n=2,m=[],l,k,j,i,h,g,f,e,d,a0,a1,a2,a3
return function $async$e5(a4,a5,a6){if(a5===1){m.push(a6)
o=n}for(;;)switch(o){case 0:a1=s.a
a2=r*4
a3=a1.length
if(!(a2<a3)){A.a(a1,a2)
o=1
break}l=a1[a2]
k=a2+1
if(!(k<a3)){A.a(a1,k)
o=1
break}j=a1[k]
k=a2+2
if(!(k<a3)){A.a(a1,k)
o=1
break}i=a1[k]
a2+=3
if(!(a2<a3)){A.a(a1,a2)
o=1
break}h=a1[a2]
a2=t.n
a1=A.b([],a2)
for(a3=i-l,k=h-j,g=0;g<2;++g){f=B.bT[g]
e=A.b([],a2)
if((l-f)*(i-f)<0)e.push((f-l)/a3)
if((j-f)*(h-f)<0)e.push((f-j)/k)
B.c.v(a1,e)}B.c.bj(a1)
a2=a1.length,d=q,g=0
case 3:if(!(g<a1.length)){o=5
break}a0=a1[g]
if(a0<=d||a0>=p){o=4
break}o=6
return a4.b=new A.f(d,a0),1
case 6:d=a0
case 4:a1.length===a2||(0,A.i)(a1),++g
o=3
break
case 5:o=7
return a4.b=new A.f(d,p),1
case 7:case 1:return 0
case 2:return a4.c=m.at(-1),3}}}},
hW(a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b=this.a,a=a2*4,a0=b.length
if(!(a>=0&&a<a0))return A.a(b,a)
s=b[a]
r=a+1
if(!(r<a0))return A.a(b,r)
q=b[r]
r=a+2
if(!(r<a0))return A.a(b,r)
p=b[r]-s
a+=3
if(!(a<a0))return A.a(b,a)
o=b[a]-q
a=a1*4
if(!(a<a0))return A.a(b,a)
n=b[a]
r=a+1
if(!(r<a0))return A.a(b,r)
m=b[r]
r=a+2
if(!(r<a0))return A.a(b,r)
l=b[r]-n
a+=3
if(!(a<a0))return A.a(b,a)
k=b[a]-m
j=Math.sqrt(p*p+o*o)
a=n-s
b=m-q
i=(a*p+b*o)/j
h=(l*p+k*o)/j
g=-i/h
f=(j-i)/h
a0=this.d
e=a0/2/h
if(g<e)g=0
if(f>1-e)f=1
if(f-g<=0)return null
d=(a*o-b*p)/j
c=(l*o-k*p)/j
if(Math.abs(d+c*g)>a0||Math.abs(d+c*f)>a0)return null
return new A.f(g,f)},
fd(a,b,c){return new A.b7(this.jH(a,b,c),t.og)},
jH(a,b,c){var s=this
return function(){var r=a,q=b,p=c
var o=0,n=2,m=[],l,k,j,i,h,g,f,e,d
return function $async$fd(a0,a1,a2){if(a1===1){m.push(a2)
o=n}for(;;)switch(o){case 0:j=r.a
i=j[0]
h=j[1]
g=j[2]
f=j[3]
e=Math.max(i,q.a)
d=Math.min(h,q.b)
j=s.b
if(!(p>=0&&p<j.length)){A.a(j,p)
o=1
break}l=Math.max(g,j[p])
j=s.c
if(!(p<j.length)){A.a(j,p)
o=1
break}k=Math.min(f,j[p])
o=e>=d||l>=k?3:4
break
case 3:o=5
return a0.b=r,1
case 5:o=1
break
case 4:o=e>i?6:7
break
case 6:o=8
return a0.b=new A.aL([i,e,g,f]),1
case 8:case 7:o=d<h?9:10
break
case 9:o=11
return a0.b=new A.aL([d,h,g,f]),1
case 11:case 10:o=l>g?12:13
break
case 12:o=14
return a0.b=new A.aL([e,d,g,l]),1
case 14:case 13:o=k<f?15:16
break
case 15:o=17
return a0.b=new A.aL([e,d,k,f]),1
case 17:case 16:case 1:return 0
case 2:return a0.c=m.at(-1),3}}}}}
A.fs.prototype={}
A.fM.prototype={
jK(d7,d8,d9,e0,e1,e2,e3,e4,e5,e6,e7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9,d0,d1,d2,d3,d4,d5=this,d6={}
if(e1<e2)return
s=d6.a=-1
r=d5.x
r.b=0
q=A.b([],t.t)
p=d5.e
o=B.a.u(p.b,4)
n=d5.r
m=n.b
d6.b=d6.c=d6.d=0
d6.e=o
d6.f=d6.r=null
d6.f=d6.r=0
l=new A.je(d6,d5,r,q)
for(k=d5.z,j=d5.Q,i=d5.as,h=d5.d,g=h==null,f=e7>0,e=d8.length,d=!g,c=e5==null,b=0,a=0,a0=0,a1=0;a1<d9.length;++a1){a2=d9[a1]
if(!(a1<e0.length))return A.a(e0,a1)
a3=e0[a1]
a4=a3-a2
if(a4<3)continue
a5=a2*2
if(!(a5<e))return A.a(d8,a5)
a6=d8[a5]
a7=(a3-1)*2
if(!(a7>=0&&a7<e))return A.a(d8,a7)
if(a6===d8[a7]){a6=a5+1
if(!(a6<e))return A.a(d8,a6)
a6=d8[a6];++a7
if(!(a7<e))return A.a(d8,a7)
a7=a6===d8[a7]
a6=a7}else a6=!1
if(a6)--a4
if(f){a8=A.BA(A.aH(d8,a5,a5+a4*2),e7)
a9=a8.length/2|0
b0=0}else{b0=a5
a8=d8
a9=a4}for(a5=a8.length,b1=0,b2=0;b2<a9;b2=b3){b3=b2+1
b4=b3===a9?0:b3
a6=b0+b2*2
if(!(a6<a5))return A.a(a8,a6)
a7=a8[a6]
b5=b0+b4*2
b6=b5+1
if(!(b6<a5))return A.a(a8,b6)
b6=a8[b6]
if(!(b5<a5))return A.a(a8,b5)
b5=a8[b5];++a6
if(!(a6<a5))return A.a(a8,a6)
b1+=a7*b6-b5*a8[a6]}if(Math.abs(b1)<1)continue
if(b1>0){l.$0()
d6.a=0
a0+=b1
if(d){if(c){for(a6=a2+a4,b2=a2,b7=0,b8=0;b2<a6;++b2){a7=b2*2
if(!(a7<e))return A.a(d8,a7)
b7+=d8[a7];++a7
if(!(a7<e))return A.a(d8,a7)
b8+=d8[a7]}b7/=a4
b8/=a4}else{a6=a1*2
a7=e5.length
if(!(a6<a7))return A.a(e5,a6)
b7=e5[a6];++a6
if(!(a6<a7))return A.a(e5,a6)
b8=e5[a6]}b9=A.wU(b7,b8,e4,e1)
d6.r=b9.a
d6.f=b9.b}for(b2=0;b2<a9;++b2){a6=b0+b2*2
if(!(a6<a5))return A.a(a8,a6)
b+=a8[a6]*b1/a9;++a6
if(!(a6<a5))return A.a(a8,a6)
a+=a8[a6]*b1/a9}}else if(d6.a>=0)q.push(B.a.u(r.b,2))
else continue
for(b2=0;b2<a9;++b2){a6=d6.d
a7=b0+b2*2
if(!(a7<a5))return A.a(a8,a7)
d6.d=a6+a8[a7]
a6=d6.c;++a7
if(!(a7<a5))return A.a(a8,a7)
d6.c=a6+a8[a7]}d6.b+=a9
a6=d5.at
a7=a9*2
if(a6.length<a7)a6=d5.at=new Float64Array(a9*4)
B.n.a7(a6,0,a7,0)
for(b5=a6.$flags|0,b2=0;b2<a9;){b6=b2*2
c0=b0+b6
if(!(c0<a5))return A.a(a8,c0)
b7=a8[c0];++c0
if(!(c0<a5))return A.a(a8,c0)
b8=a8[c0]
r.a9(b7,b8);++b2
c0=b0+(b2===a9?0:b2)*2
if(!(c0<a5))return A.a(a8,c0)
c1=a8[c0];++c0
if(!(c0<a5))return A.a(a8,c0)
c2=a8[c0]
if(b7===c1)c0=b7<0||b7>4096
else c0=!1
if(!c0)if(b8===c2)c0=b8<0||b8>4096
else c0=!1
else c0=!0
if(c0)continue
b5&2&&A.q(a6)
c0=a6.length
if(!(b6<c0))return A.a(a6,b6)
a6[b6]=c2-b8;++b6
if(!(b6<c0))return A.a(a6,b6)
a6[b6]=b7-c1}c3=f?A.BK(A.aH(a6,0,a7)):null
c4=g?null:A.wT(a6,a9,h)
for(a7=c3!=null,b5=c4!=null,b6=a6.length,c5=0,b2=0;b2<a9;++b2){c0=b2*2
if(!(c0<b6))return A.a(a6,c0)
c6=a6[c0]
c7=c0+1
if(!(c7<b6))return A.a(a6,c7)
c8=a6[c7]
if(c6===0&&c8===0)continue
if(b5){if(!(b2<c4.length))return A.a(c4,b2)
c7=c4[b2]}else c7=!1
i.A(0,c7?1:0)
b4=b2+1
if(b4===a9)b4=0
c0=b0+c0
if(!(c0<a5))return A.a(a8,c0)
c7=a8[c0];++c0
if(!(c0<a5))return A.a(a8,c0)
c0=a8[c0]
c9=b0+b4*2
if(!(c9<a5))return A.a(a8,c9)
d0=a8[c9];++c9
if(!(c9<a5))return A.a(a8,c9)
p.ad(c7,c0,d0,a8[c9])
c9=c6*c6+c8*c8
d1=Math.sqrt(c9)
if(c5+d1>16384)c5=0
c0=B.b.P(c5*2)
c5+=d1
j.a9(B.b.P(c5*2)/2,c0/2)
if(a7){c0=b2*4
c7=c3.length
if(!(c0<c7))return A.a(c3,c0)
c9=c3[c0]
d0=c0+1
if(!(d0<c7))return A.a(c3,d0)
d0=c3[d0]
d2=c0+2
if(!(d2<c7))return A.a(c3,d2)
d2=c3[d2]
c0+=3
if(!(c0<c7))return A.a(c3,c0)
k.ad(c9,d0,d2,c3[c0])}else{d3=Math.sqrt(c9)
c0=c6/d3
c7=c8/d3
k.ad(c0,c7,c0,c7)}}}l.$0()
d4=B.a.u(p.b,4)-o
if(d4===0||a0===0)return
if(e6!=null){p=d5.CW
s=B.c.ba(p,e6)
if(s<0){s=p.length
p.push(e6)}}d5.ch.push(s)
p=d5.w
p.ad(e1,e2,b/a0,a/a0)
p.ad(o,d4,m,n.b-m)
n=e3.d
p.ad(e3.a*n,e3.b*n,e3.c*n,1)},
kf(a,b){var s,r,q,p,o,n,m,l,k,j=this,i=j.w
if(i.b===0)return null
s=j.e
r=new Float32Array(A.N(A.aH(s.a,0,s.b)))
q=new Float32Array(A.N(A.aH(i.a,0,i.b)))
if(!b){i=A.b([],t.t)
s=A.ju(5,0,0)
p=new A.ex(s,null,i)}else p=a>0?j.hZ(a):j.jI()
if(b)i=new Float32Array(0)
else{i=j.f
i=new Float32Array(A.N(A.aH(i.a,0,i.b)))}if(b)s=new Float32Array(0)
else{s=j.r
s=new Float32Array(A.N(A.aH(s.a,0,s.b)))}o=p.a
n=A.to(o.b,0,o.e)
m=p.b
if(m==null)o=o.fU()
else{o=p.c
if(o===m.length)o=m
else o=B.at.I(m,0,o)}m=A.wv(r,q)
l=A.T(j.CW,t.N)
k=p.kK()
if(k==null){k=o.length
if(k===0)k=new Int32Array(0)
else k=new Int32Array(A.N(A.b([0,0,k],t.t)))}n.byteLength
return new A.fs(k,m,l,j.a,r,i,s,q,n,o,o.BYTES_PER_ELEMENT)},
iS(){var s,r,q,p,o,n,m,l,k,j=this,i=j.e,h=B.a.u(i.b,4),g=new Float64Array(h),f=new Float64Array(h)
for(s=j.w,r=0;r<s.b;r+=12){q=r+4
p=s.a
o=p.length
if(!(q<o))return A.a(p,q)
n=B.b.D(p[q])
q=r+5
if(!(q<o))return A.a(p,q)
m=n+B.b.D(p[q])
q=r+1
if(!(q<o))return A.a(p,q)
B.n.a7(g,n,m,p[q])
q=s.a
if(!(r<q.length))return A.a(q,r)
B.n.a7(f,n,m,q[r])}l=j.d
if(l!=null&&j.CW.length===0)return new A.j0(new Float32Array(A.N(A.aH(i.a,0,i.b))),g,f,l/2).kI()
i=h*5
k=new Float64Array(i)
for(r=0;r<h;++r){s=r*5
if(!(s<i))return A.a(k,s)
k[s]=r
q=s+2
if(!(q<i))return A.a(k,q)
k[q]=1
q=s+3
p=g[r]
if(!(q<i))return A.a(k,q)
k[q]=p
s+=4
p=f[r]
if(!(s<i))return A.a(k,s)
k[s]=p}return k},
jI(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9,d0,d1,d2,d3,d4,d5,d6,d7,d8,d9,e0,e1,e2,e3,e4,e5=this,e6=e5.d,e7=e5.iS(),e8=e7.length,e9=e8/5|0,f0=e9*6
for(s=e5.w,r=s.b,q=s.a,p=q.length,o=0;o<r;o+=12){n=o+7
if(!(n<p))return A.a(q,n)
f0+=B.b.D(q[n])}r=e5.f
q=B.a.u(r.b,2)
p=A.b([],t.t)
e9=A.ju(5,e9*4+q,0)
q=new Uint16Array(f0)
m=new A.ex(e9,q,p)
r=B.a.u(r.b,2)
l=new Int32Array(r)
B.B.a7(l,0,r,-1)
for(q=e9.a,p=e5.as,n=e5.ax,k=e6!=null,j=e5.z,i=e5.e,h=e5.Q,g=e5.b,f=e5.c,e=e5.ch,d=0,o=0;o<s.b;o+=12){c=new A.jb(e6)
b=s.a
a=b.length
if(!(o<a))return A.a(b,o)
a0=b[o]
a1=o+1
if(!(a1<a))return A.a(b,a1)
a2=b[a1]
a1=B.a.u(o,12)
if(!(a1<e.length))return A.a(e,a1)
a3=e[a1]+1
b=a3>0
a4=b?0:e5.eY(o)
a5=new A.jc(e5,a0,a2)
a6=a5.$1(a2)
a7=g.cA(a2,a0,f,1)
a=o+4
a1=s.a
a8=a1.length
if(!(a<a8))return A.a(a1,a)
a=a1[a]
a9=o+5
if(!(a9<a8))return A.a(a1,a9)
b0=a+a1[a9]
for(;;){if(d<e8){if(!(d>=0))return A.a(e7,d)
a=e7[d]<b0}else a=!1
if(!a)break
A:{if(!(d>=0&&d<e8))return A.a(e7,d)
b1=B.b.D(e7[d])
a=d+1
if(!(a<e8))return A.a(e7,a)
b2=e7[a]
a=d+2
if(!(a<e8))return A.a(e7,a)
b3=e7[a]
a=d+3
if(!(a<e8))return A.a(e7,a)
b4=e7[a]
a=d+4
if(!(a<e8))return A.a(e7,a)
b5=e7[a]
a=b1*4
a1=i.a
a8=a1.length
if(!(a>=0&&a<a8))return A.a(a1,a)
b6=a1[a]
a9=a+1
if(!(a9<a8))return A.a(a1,a9)
b7=a1[a9]
b8=a+2
if(!(b8<a8))return A.a(a1,b8)
b9=a1[b8]
c0=a+3
if(!(c0<a8))return A.a(a1,c0)
c1=a1[c0]
if(b6===b9&&b7===c1)break A
if(B.a.O(e9.e,q)-m.d>65531){m.cC()
B.B.a7(l,0,r,-1)}a1=j.a
a8=a1.length
if(!(a<a8))return A.a(a1,a)
c2=a1[a]
if(!(a9<a8))return A.a(a1,a9)
c3=A.rf(c2,a1[a9])
a1=j.a
a8=a1.length
if(!(a<a8))return A.a(a1,a)
a=a1[a]
if(!(b8<a8))return A.a(a1,b8)
b8=a1[b8]
if(a===b8){if(!(a9<a8))return A.a(a1,a9)
a=a1[a9]
if(!(c0<a8))return A.a(a1,c0)
a=a===a1[c0]}else a=!1
if(a)c4=c3
else{if(!(c0<a8))return A.a(a1,c0)
c4=A.rf(b8,a1[c0])}c5=b9-b6
c6=c1-b7
if(b3<1){b9=b6+c5*b3
c1=b7+c6*b3}if(b2>0){b6+=c5*b2
b7+=c6*b2}if(k){a=p.a
if(!(b1>=0&&b1<a.length))return A.a(a,b1)
a=a[b1]===1}else a=!0
a1=new A.jd(a?0:A.yh(b6,b7,b9,c1,e6),c)
a8=(b6+b9)/2
a9=(b7+c1)/2
a=a8<0||a8>4096?0.7:0
c7=a+(a9<0||a9>4096?1.4:0)
if(k&&c7>0){c8=c7*e6/Math.sqrt(c5*c5+c6*c6)
a=c6*c8
b6-=a
b9-=a
a=c5*c8
b7+=a
c1+=a}if(b){a=b1*2
a8=h.a
if(!(a>=0&&a<a8.length))return A.a(a8,a)
c9=a8[a]}else c9=a4
if(b){a=b1*2+1
a8=h.a
if(!(a>=0&&a<a8.length))return A.a(a8,a)
d0=a8[a]}else d0=a4
a=b1*2
a8=n.a
a9=a8.length
if(!(a>=0&&a<a9))return A.a(a8,a)
b8=a8[a];++a
if(!(a<a9))return A.a(a8,a)
d1=A.re(b8,a8[a])
d2=b4===a2?a6:a5.$1(b4)
d3=b5===a0?a7:a5.$1(b5)
a=p.a
if(!(b1>=0&&b1<a.length))return A.a(a,b1)
d4=a[b1]===1
d5=a1.$2(b4,0)
d6=a1.$2(b4,1)
d7=a1.$2(b5,0)
d8=a1.$2(b5,1)
d9=m.bG(b6,b7,d5,d2,a3,c9,d1,c3,d4)
e0=m.bG(b9,c1,d6,d2,a3,d0,d1,c4,d4)
e1=m.bG(b9,c1,d8,d3,a3,d0,d1,c4,d4)
e2=m.bG(b6,b7,d7,d3,a3,c9,d1,c3,d4)
m.ab(d9,e0,e1)
m.ab(d9,e1,e2)}d+=5}b=o+6
a=s.a
a1=a.length
if(!(b<a1))return A.a(a,b)
e3=B.b.D(a[b])
b=o+7
if(!(b<a1))return A.a(a,b)
e4=new A.ja(e5,l,m,c,a0,a3,a4)
for(b=e3+B.b.D(a[b]),b1=e3;b1<b;b1+=3){if(B.a.O(e9.e,q)-m.d>65531){m.cC()
B.B.a7(l,0,r,-1)}m.ab(e4.$1(b1),e4.$1(b1+1),e4.$1(b1+2))}}return m},
eY(a){var s,r,q=a+8,p=this.w.a,o=p.length
if(!(q<o))return A.a(p,q)
q=B.b.M(p[q]*255)
s=a+9
if(!(s<o))return A.a(p,s)
s=B.b.M(p[s]*255)
r=a+10
if(!(r<o))return A.a(p,r)
return q+s*256+B.b.M(p[r]*255)*65536},
hZ(d4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8=this,c9=A.b([],t.n),d0=t.t,d1=A.b([],d0),d2=new A.hm(10,4096/d4,c9,d1),d3=new Float32Array(40)
for(s=c8.w,r=c8.r,q=c8.ay,p=c8.f,o=c8.ax,n=c8.z,m=c8.e,l=c8.Q,k=c8.ch,j=0;j<s.b;j+=12){i=s.a
h=i.length
if(!(j<h))return A.a(i,j)
g=i[j]
f=j+1
if(!(f<h))return A.a(i,f)
e=i[f]
f=B.a.u(j,12)
if(!(f<k.length))return A.a(k,f)
d=k[f]+1
i=d>0
c=i?0:c8.eY(j)
b=new A.j5(d3,d)
a=new A.j6(c8,e,g)
a0=a.$1(0)
a1=a.$1(1)
h=j+4
f=s.a
a2=f.length
if(!(h<a2))return A.a(f,h)
a3=B.b.D(f[h])
h=j+5
if(!(h<a2))return A.a(f,h)
for(h=a3+B.b.D(f[h]),a4=a3;a4<h;++a4){f=a4*4
a2=m.a
a5=a2.length
if(!(f>=0&&f<a5))return A.a(a2,f)
a6=a2[f]
a7=f+1
if(!(a7<a5))return A.a(a2,a7)
a8=a2[a7]
a9=f+2
if(!(a9<a5))return A.a(a2,a9)
b0=a2[a9]
b1=f+3
if(!(b1<a5))return A.a(a2,b1)
b2=a2[b1]
if(a6===b0&&a8===b2)continue
if(i){a2=a4*2
a5=l.a
if(!(a2>=0&&a2<a5.length))return A.a(a5,a2)
b3=a5[a2]}else b3=c
if(i){a2=a4*2+1
a5=l.a
if(!(a2>=0&&a2<a5.length))return A.a(a5,a2)
b4=a5[a2]}else b4=c
a2=a4*2
a5=o.a
b5=a5.length
if(!(a2>=0&&a2<b5))return A.a(a5,a2)
b6=a5[a2];++a2
if(!(a2<b5))return A.a(a5,a2)
b7=a5[a2]
a2=n.a
a5=a2.length
if(!(f<a5))return A.a(a2,f)
b8=a2[f]
if(!(a7<a5))return A.a(a2,a7)
b9=a2[a7]
if(!(a9<a5))return A.a(a2,a9)
c0=a2[a9]
if(!(b1<a5))return A.a(a2,b1)
c1=a2[b1]
b.$10(0,a6,a8,e,a0,b3,b8,b9,b6,b7)
b.$10(1,b0,b2,e,a0,b4,c0,c1,b6,b7)
b.$10(2,b0,b2,g,a1,b4,c0,c1,b6,b7)
b.$10(3,a6,a8,g,a1,b3,b8,b9,b6,b7)
d2.cc(0,d3,0,1,2)
d2.cc(0,d3,0,2,3)}i=j+6
h=s.a
f=h.length
if(!(i<f))return A.a(h,i)
c2=B.b.D(h[i])
i=j+7
if(!(i<f))return A.a(h,i)
for(i=c2+B.b.D(h[i]),a4=c2;a4<i;a4+=3){for(c3=0;c3<3;++c3){h=a4+c3
f=r.a
if(!(h>=0&&h<f.length))return A.a(f,h)
c4=B.b.D(f[h])*2
h=q.a
f=h.length
if(!(c4>=0&&c4<f))return A.a(h,c4)
b6=h[c4]
a2=c4+1
if(!(a2<f))return A.a(h,a2)
b7=h[a2]
h=p.a
f=h.length
if(!(c4<f))return A.a(h,c4)
a5=h[c4]
if(!(a2<f))return A.a(h,a2)
b.$10(c3,a5,h[a2],g,1,c,0,0,b6,b7)}d2.cc(0,d3,0,1,2)}}s=c9.length
r=d1.length
d0=A.b([],d0)
s=A.ju(5,s/10|0,r)
c5=new A.ex(s,null,d0)
for(c6=0;d0=c9.length,c6<d0;c6+=10){r=c9[c6]
q=c6+1
if(!(q<d0))return A.a(c9,q)
q=c9[q]
p=c6+2
if(!(p<d0))return A.a(c9,p)
p=c9[p]
o=c6+3
if(!(o<d0))return A.a(c9,o)
o=c9[o]
n=c6+4
if(!(n<d0))return A.a(c9,n)
n=B.b.M(c9[n])
m=c6+5
if(!(m<d0))return A.a(c9,m)
m=c9[m]
l=c6+8
if(!(l<d0))return A.a(c9,l)
l=c9[l]
k=c6+9
if(!(k<d0))return A.a(c9,k)
k=A.re(l,c9[k])
l=c6+6
d0=c9.length
if(!(l<d0))return A.a(c9,l)
l=c9[l]
i=c6+7
if(!(i<d0))return A.a(c9,i)
c5.h0(r,q,p,o,n,m,k,A.rf(l,c9[i]))}for(d0=d1.length,c7=0;c7<d1.length;d1.length===d0||(0,A.i)(d1),++c7)s.ai(d1[c7])
return c5}}
A.je.prototype={
$0(){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=h.a,f=g.b
if(f>0){s=h.b
r=s.d==null
q=r?Math.floor(g.d/f):g.r
p=r?Math.floor(g.c/g.b):g.f
for(o=g.e,f=s.e,r=s.ax;o<B.a.u(f.b,4);++o)r.a9(q,p)
if(g.a>=0&&h.c.b>=6)for(f=h.c,s=s.ay,n=0;n<B.a.u(f.b,2);++n)s.a9(q,p)}g.b=g.d=g.c=0
f=h.b
g.e=B.a.u(f.e.b,4)
if(g.a<0||h.c.b<6){h.c.b=0
B.c.S(h.d)
g.a=-1
return}m=f.y
if(m===$)m=f.y=new A.fF(f.x)
s=h.d
l=A.tl(m,s)
r=f.f
k=B.a.u(r.b,2)
j=h.c
r.dl(j.a,0,j.b)
for(r=l.length,f=f.r,i=0;i<l.length;l.length===r||(0,A.i)(l),++i)f.A(0,k+l[i])
j.b=0
B.c.S(s)
g.a=-1},
$S:0}
A.j8.prototype={
$1(a){var s,r,q=this.a,p=a*2,o=q.length
if(!(p<o))return A.a(q,p)
s=q[p];++p
if(!(p<o))return A.a(q,p)
r=q[p]
return Math.sqrt(s*s+r*r)},
$S:4}
A.j7.prototype={
$2(a,b){var s,r,q,p,o=this.a,n=a*2,m=o.length
if(!(n>=0&&n<m))return A.a(o,n)
s=o[n]
r=b*2
if(!(r>=0&&r<m))return A.a(o,r)
q=o[r];++n
if(!(n<m))return A.a(o,n)
n=o[n];++r
if(!(r<m))return A.a(o,r)
r=o[r]
o=this.b
m=o.length
if(!(a>=0&&a<m))return A.a(o,a)
p=o[a]
if(!(b>=0&&b<m))return A.a(o,b)
return s*q+n*r<0.866*p*o[b]},
$S:110}
A.j9.prototype={
$1(a){return B.a.E(a*this.a,-2048,6112)},
$S:4}
A.jb.prototype={
$1(a){return this.a==null?a:B.b.E(B.b.P(a*8),0,16383)/8},
$S:3}
A.jc.prototype={
$1(a){var s=this.a,r=this.b,q=this.c,p=r>q?(a-q)/(r-q):0
return s.b.cA(q,r,s.c,p)},
$S:3}
A.jd.prototype={
$2(a,b){var s=this.a,r=this.b
return s===0?r.$1(a):J.wa(r.$1(a))-(s+b)*2048},
$S:111}
A.ja.prototype={
$1(a){var s,r,q,p,o,n,m,l=this,k=l.a,j=k.r.a
if(!(a>=0&&a<j.length))return A.a(j,a)
s=B.b.D(j[a])
j=l.b
if(!(s>=0&&s<j.length))return A.a(j,s)
if(j[s]<0){r=s*2
q=k.f.a
p=q.length
if(!(r>=0&&r<p))return A.a(q,r)
o=q[r]
n=r+1
if(!(n<p))return A.a(q,n)
q=q[n]
p=l.d.$1(l.e)
k=k.ay.a
m=k.length
if(!(r<m))return A.a(k,r)
r=k[r]
if(!(n<m))return A.a(k,n)
n=l.c.h0(o,q,p,1,l.f,l.r,A.re(r,k[n]),0)
j.$flags&2&&A.q(j)
j[s]=n}return j[s]},
$S:22}
A.j5.prototype={
$10(a,b,c,d,e,f,g,h,i,j){return B.Z.bL(this.a,a*10,A.b([b,c,d,e,this.b,f,g,h,i,j],t.n))},
$S:112}
A.j6.prototype={
$1(a){var s=this.a
return s.b.cA(this.b,this.c,s.c,a)},
$S:3}
A.ex.prototype={
cC(){var s=this,r=s.d,q=s.e
B.c.v(s.f,A.b([r,q,s.c-q],t.t))
q=s.a
s.d=B.a.O(q.e,q.a)
s.e=s.c},
ab(a,b,c){var s,r,q,p,o=this,n=o.b
n.toString
s=o.c
r=o.c=s+1
q=o.d
n.$flags&2&&A.q(n)
p=n.length
if(!(s<p))return A.a(n,s)
n[s]=a-q
s=o.c=r+1
if(!(r<p))return A.a(n,r)
n[r]=b-q
o.c=s+1
if(!(s<p))return A.a(n,s)
n[s]=c-q},
kK(){var s=this
if(s.b==null)return null
if(s.c>s.e)s.cC()
return new Int32Array(A.N(s.f))},
bG(a,b,c,d,e,f,g,h,i){var s=B.a.E(B.b.M(d*127),0,127),r=A.jP(a)+s*131072,q=A.jP(b)+(h&127)*131072,p=this.a,o=i?-r:r,n=h>=512?-q:q
p.ad(o,n,c,e===0?f:-1-B.b.M(f*8)-(Math.min(e,63)-1)*262144)
p.A(0,g+(B.a.L(h,7)&3)*4194304)
return B.a.O(p.e,p.a)-1},
h0(a,b,c,d,e,f,g,h){return this.bG(a,b,c,d,e,f,g,h,!1)}}
A.mz.prototype={
$1(a){return a<=0||a>=4096},
$S:21}
A.my.prototype={
$1(a){return B.a.E(B.b.M(a/4),-512,1535)+512},
$S:23}
A.bK.prototype={
en(a){var s,r,q,p,o,n,m,l,k,j,i,h=this,g="features",f=t.f
if(!f.b(a))return
switch(a.h(0,"type")){case"FeatureCollection":s=a.h(0,g)
if(t.j.b(s))J.qT(s,h.gij())
break
case"Feature":r=a.h(0,"properties")
q=A.u(t.N,t.X)
if(f.b(r))for(p=r.ga6(),p=p.gn(p);p.k();){o=p.gl()
q.m(0,A.r(o.a),o.b)}if(h.b)n=h.c++
else{p=h.a
n=p!=null?q.h(0,p):a.h(0,"id")}q.U(0,"$id")
if(n!=null)q.m(0,"$id",n)
m=a.h(0,"geometry")
if(!h.eM(q,f.b(m)?m.h(0,"type"):null))return
h.cW(m,q)
break
case"vmap:packed":f=a.h(0,"kind")
f.toString
A.af(f)
q=a.h(0,"places")
q.toString
t.Z.a(q)
p=t.ba
o=p.a(a.h(0,"parts"))
p=p.a(a.h(0,g))
l=t.g.a(a.h(0,"ids"))
k=a.h(0,"names")
k.toString
j=t.j
k=J.bd(j.a(k),t.N)
i=a.h(0,"columns")
i.toString
h.j0(new A.kL(f,q,o,p,l,k,J.bd(j.a(i),t.W)))
break
default:h.cW(a,B.f)}},
eM(a,b){var s,r,q=this.d
if(q==null)return!0
s=this.e
s.b=a
A:{if("Point"===b||"MultiPoint"===b){r="Point"
break A}if("LineString"===b||"MultiLineString"===b){r="LineString"
break A}if("Polygon"===b||"MultiPolygon"===b){r="Polygon"
break A}r=""
break A}s.c=r
return q.$1(s)},
j0(a){var s,r,q,p,o,n,m,l,k,j=a.a
switch(j){case"Point":s=1
break
case"LineString":s=2
break
default:s=3
break}for(r=s===3,q=t.w,p=0;p<a.gi(0);++p){o=a.kO(p)
if(!this.eM(o,j))continue
n=A.b([],q)
for(m=a.kJ(p),l=m.length,k=0;k<m.length;m.length===l||(0,A.i)(m),++k)n.push(A.x0(m[k]))
this.aO(s,o,r?A.tt(n):n)}},
cW(a,b){var s,r,q,p,o,n,m,l=this
if(!t.f.b(a))return
s=a.h(0,"coordinates")
switch(a.h(0,"type")){case"Point":l.aO(1,b,A.b([A.fQ([s])],t.w))
break
case"MultiPoint":if(t.j.b(s))l.aO(1,b,A.b([A.fQ(s)],t.w))
break
case"LineString":if(t.j.b(s))l.aO(2,b,A.b([A.fQ(s)],t.w))
break
case"MultiLineString":r=t.j
if(r.b(s)){q=A.b([],t.w)
for(p=J.D(s);p.k();){o=p.gl()
if(r.b(o))q.push(A.fQ(o))}l.aO(2,b,q)}break
case"Polygon":if(t.j.b(s))l.aO(3,b,l.em(s))
break
case"MultiPolygon":r=t.j
if(r.b(s)){q=A.b([],t.w)
for(p=J.D(s);p.k();){n=p.gl()
if(r.b(n))B.c.v(q,l.em(n))}l.aO(3,b,q)}break
case"GeometryCollection":m=a.h(0,"geometries")
if(t.j.b(m))for(r=J.D(m);r.k();)l.cW(r.gl(),b)
break}},
em(a){var s,r,q,p,o=A.b([],t.w)
for(s=J.D(a),r=t.j;s.k();){q=s.gl()
if(r.b(q))p=A.fQ(q)
else p=new Float64Array(0)
o.push(p)}return A.tt(o)},
aO(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h,g,f
if(this.r&&a===1){for(s=c.length,r=this.w,q=0;q<c.length;c.length===s||(0,A.i)(c),++q){p=c[q]
for(o=p.length,n=0;n<o;n+=2){m=p[n]
l=n+1
if(!(l<o))return A.a(p,l)
r.push(new A.bG(m,p[l],1,b))}}return}for(s=c.length,k=1/0,j=1/0,i=-1/0,h=-1/0,q=0;q<s;++q){p=c[q]
for(r=p.length,n=0;n<r;n+=2){g=p[n]
if(g<k)k=g
if(g>i)i=g
o=n+1
if(!(o<r))return A.a(p,o)
f=p[o]
if(f<j)j=f
if(f>h)h=f}}if(k>i)return
this.f.push(new A.hR(a,b,c,k,j,i,h))},
aC(a5,a6,a7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=this,c=B.a.a8(1,a5),b=d.y/4096/c,a=d.z/4096/c,a0=a6/c,a1=a7/c,a2=(a6+1)/c,a3=(a7+1)/c,a4=A.b([],t.q)
for(s=d.f,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
o=p.a===2?a:b
for(n=p.d,m=1+o,l=p.f,k=-o,j=l<=1,i=n>=0,h=0;h<3;++h){g=B.bV[h]
f=g!==0
if(f&&n+g>m)continue
if(f&&l+g<k)continue
if(g<0&&j)continue
if(g>0&&i)continue
d.hJ(p,g,c,a6,a7,o,a0,a1,a2,a3,a4)}}s=d.x
if(s==null)s=null
else{r=s.b
r===$&&A.e()
s=B.a.E(a5,0,s.a.b+1)
if(!(s>=0&&s<r.length))return A.a(r,s)
s=r[s]}if(s==null)s=B.aa
r=s.length
n=t.w
m=a0-b
l=a2+b
k=a1-b
j=a3+b
q=0
for(;q<s.length;s.length===r||(0,A.i)(s),++q){e=s[q]
i=e.a
f=!0
if(!(i<m))if(!(i>l)){f=e.b
f=f<k||f>j}if(f)continue
f=new Float64Array(2)
f[0]=B.b.P((i*c-a6)*4096*2)/2
f[1]=B.b.P((e.b*c-a7)*4096*2)/2
a4.push(new A.du(null,1,e.d,A.b([f],n)))}return a4.length===0?B.aU:A.b([new A.hZ(a4)],t.U)},
hJ(a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b
if(a.f+a0<a5-a4||a.d+a0>a7+a4||a.r<a6-a4||a.e>a8+a4)return
s=A.b([],t.w)
r=a.a
q=r===2?A.b([],t.n):null
for(p=a.c,o=p.length,n=t.n,m=0;m<p.length;p.length===o||(0,A.i)(p),++m){l=p[m]
k=l.length
j=new Float64Array(k)
for(i=0;i<k;i+=2){j[i]=B.b.P(((l[i]+a0)*a1-a2)*4096*2)/2
h=i+1
if(!(h<k))return A.a(l,h)
j[h]=B.b.P((l[h]*a1-a3)*4096*2)/2}switch(r){case 1:s.push(j)
break
case 2:g=A.b([],n)
f=this.hK(j,s,g)
for(k=g.length,h=1/f,e=f===0,d=0;d<g.length;g.length===k||(0,A.i)(g),++d){c=g[d]
q.toString
q.push(e?0:c/f)
q.push(e?0:h)}break
default:b=this.hL(j)
if(b.length>=6)s.push(b)}}if(s.length!==0)a9.push(new A.du(q,r,a.b,s))},
hK(a,b,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c={}
c.a=A.b([],t.n)
c.b=0
s=new A.jr(c,b,a0)
for(r=a.length,q=this.z,p=-q,q=4096+q,o=0,n=2;n<r;n+=2,o=f){m={}
l=a[n-2]
k=a[n-1]
j=a[n]-l
i=n+1
if(!(i<r))return A.a(a,i)
h=a[i]-k
g=Math.sqrt(j*j+h*h)
f=o+g
m.a=0
m.b=1
i=m.c=!0
e=new A.jq(m)
e.$2(-j,l-p)
e.$2(j,q-l)
e.$2(-h,k-p)
e.$2(h,q-k)
if(!m.c){s.$0()
continue}if(!(m.a>0)?c.a.length===0:i){s.$0()
i=m.a
c.b=o+g*i
d=c.a
d.push(l+j*i)
d.push(k+h*m.a)}i=c.a
i.push(l+j*m.b)
i.push(k+h*m.b)
if(m.b<1)s.$0()}s.$0()
return o},
hL(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d
for(s=this.y,r=4096+s,s=-s,q=t.n,p=a,o=0;o<4;++o){n=A.b([],q)
m=new A.js(this,o)
l=p.length
if(l<6)return new Float64Array(0)
k=p[l-2]
j=p[l-1]
i=m.$2(k,j)
for(h=0;h<l;h+=2,i=d,j=e,k=g){g=p[h]
f=h+1
if(!(f<l))return A.a(p,f)
e=p[f]
d=m.$2(g,e)
if(d!==i){switch(o){case 0:f=(s-k)/(g-k)
break
case 1:f=(r-k)/(g-k)
break
case 2:f=(s-j)/(e-j)
break
default:f=(r-j)/(e-j)
break}n.push(k+(g-k)*f)
n.push(j+(e-j)*f)}if(d){n.push(g)
n.push(e)}}p=new Float64Array(A.N(n))}return p}}
A.jr.prototype={
$0(){var s=this.a,r=s.a
if(r.length>=4){this.b.push(new Float64Array(A.N(r)))
this.c.push(s.b)}s.a=A.b([],t.n)},
$S:0}
A.jq.prototype={
$2(a,b){var s,r=this.a
if(!r.c)return
if(a===0){if(b<0)r.c=!1
return}s=b/a
if(a<0){if(s>r.b)r.c=!1
else if(s>r.a)r.a=s}else if(s<r.a)r.c=!1
else if(s<r.b)r.b=s},
$S:25}
A.js.prototype={
$2(a,b){var s=this.a.y
switch(this.b){case 0:s=a>=-s
break
case 1:s=a<=4096+s
break
case 2:s=b>=-s
break
default:s=b<=4096+s
break}return s},
$S:20}
A.hR.prototype={}
A.hZ.prototype={
gar(){return""},
gaW(){return 4096},
$iby:1,
gaX(){return this.a}}
A.du.prototype={
aU(a){return this.c},
bf(a){var s,r,q,p,o,n,m,l,k
for(s=this.d,r=s.length,q=a.c,p=0;p<s.length;s.length===r||(0,A.i)(s),++p){o=s[p]
q.push(a.b>>>1)
for(n=o.length,m=0;m<n;m+=2){l=o[m]
k=m+1
if(!(k<n))return A.a(o,k)
a.bz(l,o[k])}}q.push(a.b>>>1)},
$ici:1,
$itT:1,
ga2(){return this.b}}
A.jO.prototype={}
A.jt.prototype={
ad(a,b,c,d){var s,r,q,p,o=this
if(o.e+4>o.b.length)o.cY(4)
s=o.b
r=o.e
s.$flags&2&&A.q(s)
q=s.length
if(!(r>=0&&r<q))return A.a(s,r)
s[r]=a
p=r+1
if(!(p<q))return A.a(s,p)
s[p]=b
p=r+2
if(!(p<q))return A.a(s,p)
s[p]=c
p=r+3
if(!(p<q))return A.a(s,p)
s[p]=d
o.e=r+4},
A(a,b){var s,r,q=this
if(q.e===q.b.length)q.cY(1)
s=q.b
r=q.e++
s.$flags&2&&A.q(s)
if(!(r>=0&&r<s.length))return A.a(s,r)
s[r]=b},
ab(a,b,c){this.ai(a)
this.ai(b)
this.ai(c)},
ai(a){var s,r,q,p=this,o=p.c
if(o!=null){s=a<65535
if(s&&p.f<o.length){s=p.f++
o.$flags&2&&A.q(o)
if(!(s<o.length))return A.a(o,s)
o[s]=a
return}if(s){s=p.f
r=Math.max(64,s+B.a.u(s,2))
q=p.c=new Uint16Array(r)
B.at.a_(q,0,s,o)
s=p.f++
if(!(s<r))return A.a(q,s)
q[s]=a
return}s=p.f
r=Math.max(64,s+B.a.u(s,2))
r=new Uint32Array(r)
B.q.a_(r,0,s,o)
p.d=r
p.c=null
s=r}else{s=p.f
r=p.d
if(s===r.length){q=Math.max(64,s+B.a.u(s,2))
q=new Uint32Array(q)
B.q.a_(q,0,s,r)
p.d=q
s=q}else s=r}r=p.f++
s.$flags&2&&A.q(s)
if(!(r<s.length))return A.a(s,r)
s[r]=a},
kX(a,b,c,d){var s,r,q,p,o,n=this,m=n.e,l=n.a,k=(b-a)*l,j=m+k
if(j>n.b.length)n.cY(k)
s=n.b
B.Z.a0(s,m,j,s,a*l)
for(s=n.b,r=s.length,q=s.$flags|0,p=m;p<j;p+=l){if(!(p>=0&&p<r))return A.a(s,p)
o=s[p]
q&2&&A.q(s)
s[p]=o+c
o=p+1
if(!(o<r))return A.a(s,o)
s[o]=s[o]+d}n.e+=k},
kW(a,b,c){var s,r
for(s=a;s<b;++s){r=this.c
if(r==null)r=null
else{if(!(s<r.length))return A.a(r,s)
r=r[s]}if(r==null){r=this.d
if(!(s<r.length))return A.a(r,s)
r=r[s]}this.ai(r+c)}},
ci(a,b){var s=this.b,r=a*this.a+b
if(!(r<s.length))return A.a(s,r)
return s[r]},
cY(a){var s=this.e,r=Math.max(s+a,Math.max(64,s+B.a.u(s,2)))
r=new Float32Array(r)
B.Z.a_(r,0,s,this.b)
this.b=r},
fU(){var s,r,q,p,o,n=this,m=n.c
if(m!=null){s=n.f
r=m.BYTES_PER_ELEMENT
q=A.av(0,s,B.a.O(m.byteLength,r))*r
if(B.a.N(q,2)!==0)A.Z(A.aG("The number of bytes to view must be a multiple of 2",null))
return J.wf(B.at.gaJ(m),m.byteOffset+0*r,B.a.u(q,2))}s=n.d
p=n.f
r=s.BYTES_PER_ELEMENT
q=A.av(0,p,B.a.O(s.byteLength,r))*r
if(B.a.N(q,4)!==0)A.Z(A.aG(u.a,null))
o=J.wg(B.q.gaJ(s),s.byteOffset+0*r,B.a.u(q,4))
return B.a.O(n.e,n.a)<=65535?new Uint16Array(A.N(o)):o}}
A.jQ.prototype={
cv(){var s,r,q,p,o=this,n=A.aA(o.a),m=A.aA(o.b),l=A.b([],t.D)
for(s=o.x,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
l.push([p.a,p.b])}return[n,m,l,o.y,o.w,o.r,o.f,o.e]}}
A.nz.prototype={
dd(a,b){var s=this,r=s.e
if(r.length-s.y>=76)s.eh()
s.z=(r.length-s.y)*131072
r.push(new A.f(a,b))},
eh(){var s=this,r=s.d,q=r.f,p=s.x
if(q===p)return
B.c.v(s.f,A.b([p,q-p,s.y],t.t))
s.x=r.f
s.y=s.e.length},
er(a,b,c,d,e,f){var s,r
if(b===-32768)s=0
else s=b===32767?131071:A.jP(b)
r=this.d
r.ad(A.jP(a)+this.z,s+c*131072,d,e)
if(this.a)r.A(0,f)},
cX(a,b,c,d,e){return this.er(a,b,c,d,e,0)},
gh1(){var s=this.d
return B.a.O(s.e,s.a)},
ct(a){},
dF(a,b){var s
this.cX(a,b,this.Q,0,0)
s=this.d
return B.a.O(s.e,s.a)-1},
cD(a,b,c,d,e,f,g,h,i){var s,r,q=this,p=q.at?A.e0(h,i):0,o=!q.a&&q.at&&!q.as,n=q.Q,m=o?49:0,l=A.e0(c,d)
if(!q.as)s=p
else s=q.ax?g:f
r=q.ax?f:p
q.er(a,b,n+e*7+m,l,s,r)
r=q.d
return B.a.O(r.e,r.a)-1},
ab(a,b,c){return this.d.ab(a,b,c)},
fB(a,b){var s=this.ay
if(s==null)s=null
else{s.A(0,a)
s.A(0,b)}return s},
hc(a,b,c,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=this
d.dd(a,a1.b)
s=a0.y
r=!s&&A.x5(c)
q=d.f.length/3|0
if(c instanceof A.br&&c.db!=null){p=d.r
if(p.length===0||B.c.gF(p).a!==a||B.c.gF(p).b!==q)p.push(new A.Q(a,q,new A.df(new Uint32Array(256))))
o=B.c.gF(p).c}else o=null
p=d.d
n=p.a
m=B.a.O(p.e,n)
l=p.f
k=o==null
j=k?null:o.b
if(j==null)j=0
i=d.w
h=i.h(0,a1)
g=!1
if(h!=null)if(h.b===r)g=k||h.w!=null
if(g){s=h.d
f=m-s
p.kX(s,h.e,d.z-h.c,(b-h.a)*131072)
p.kW(h.f,h.r,f)
if(!k)for(e=h.x,s=h.y,p=h.w;e<s;++e){n=p.a
if(!(e<n.length))return A.a(n,e)
o.A(0,n[e]+f)}return}d.Q=b
d.as=a0.w
d.at=s
d.ax=r
d.ay=o
a1.dE(d,a0,d.b,d.c)
d.ay=null
s=p.f
if(s===l){p.e=m*n
s=d.e
if(0>=s.length)return A.a(s,-1)
s.pop()
return}g=d.z
n=B.a.O(p.e,n)
p=k?null:o.b
i.m(0,a1,new A.iq(b,r,g,m,n,l,s,o,j,p==null?0:p))},
ku(a){var s,r,q,p,o,n=this.r
if(n.length===0||B.c.gF(n).a!==a)return
if(B.c.gF(n).b!==(this.f.length/3|0))return
s=n.length
if(s>1&&n[s-2].a===a)return
if(0>=s)return A.a(n,-1)
r=n.pop().c
for(q=0;q<r.b;q+=2){n=r.a
s=n.length
if(!(q<s))return A.a(n,q)
p=n[q]
o=q+1
if(!(o<s))return A.a(n,o)
this.i1(p,n[o])}},
i1(b0,b1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6=4095,a7=new A.nA(this),a8=a7.$2(b0,1),a9=a7.$2(b1,1)
if(a8===0||a8===131071||a9===0||a9===131071)return
s=a7.$2(b1,0)
r=a7.$2(b0,0)
if(typeof s!=="number")return s.b0()
if(typeof r!=="number")return A.ae(r)
q=s-r
p=a9-a8
o=Math.sqrt(q*q+p*p)
if(o===0)return
n=-p/o
m=q/o
s=this.d
r=s.a
l=B.a.O(s.e,r)
for(k=this.a,j=-m,i=-n*128,h=0.5-i,g=m*128,f=n*128,e=0.5-f,d=0.5-g,c=0;c<4;++c){b=c<2?b0:b1
a=(c&1)===0
a0=a?1:2
a1=s.b
a2=b*r
a3=a1.length
if(!(a2<a3))return A.a(a1,a2)
a4=a1[a2];++a2
if(!(a2<a3))return A.a(a1,a2)
a2=a1[a2]
if(a){a5=(f<0?-B.b.D(e):B.b.D(f+0.5))+2048
if(a5<0)a1=0
else a1=a5>4095?a6:a5
a5=(g<0?-B.b.D(d):B.b.D(g+0.5))+2048
if(a5<0)a3=0
else a3=a5>4095?a6:a5
a3=a1+a3*4096
a1=a3}else{a5=(i<0?-B.b.D(h):B.b.D(i+0.5))+2048
if(a5<0)a1=0
else a1=a5>4095?a6:a5
a3=j*128
a5=(a3<0?-B.b.D(0.5-a3):B.b.D(a3+0.5))+2048
if(a5<0)a3=0
else a3=a5>4095?a6:a5
a3=a1+a3*4096
a1=a3}s.ad(a4,a2+a0*7*131072,a1,0)
if(k)s.A(0,0)}r=l+1
k=l+2
s.ab(l,r,k)
s.ab(r,l+3,k)},
kL(a,b,c,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d
if(c instanceof A.bF){s=c.db?0:1
r=s+(c.dx?0:2)
s=a0.b
a1.b=s==null?B.f:s
s=c.dy
s=A.z(s==null?null:s.$1(a1))
if(s==null)s=0
q=Math.max(0,s)}else{r=0
q=0}p=b+r*7
this.dd(a,a0.b)
for(s=a0.c,o=this.d,n=o.a,m=0;m<B.a.u(s.b,2);++m){l=B.a.O(o.e,n)
for(k=$.w_(),j=m*2,i=j+1,h=0;h<4;++h){g=k[h]
f=s.a
e=f.length
if(!(j<e))return A.a(f,j)
d=f[j]
if(!(i<e))return A.a(f,i)
this.cX(d,f[i],p,g,q)}k=l+2
o.ai(l)
o.ai(l+1)
o.ai(k)
o.ai(l)
o.ai(k)
o.ai(l+3)}},
jZ(a,b,c,a0,a1){var s,r,q,p,o,n,m,l,k,j,i,h,g=this,f=A.b([],t.n),e=A.b([],t.t),d=new A.hm(2,a1,f,e)
for(s=a0.jV(c,g.b,g.c),r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
o=p.a
n=p.c
for(p=n.length,m=0;l=m+2,l<p;m+=3){if(!(m<p))return A.a(n,m)
k=n[m]
j=m+1
if(!(j<p))return A.a(n,j)
d.cc(0,o,k,n[j],n[l])}}if(e.length===0)return
g.dd(a,a0.b)
s=g.d
i=B.a.O(s.e,s.a)
for(h=0;r=f.length,h<r;h+=2){p=f[h]
l=h+1
if(!(l<r))return A.a(f,l)
g.cX(p,f[l],b,0,0)}for(f=e.length,q=0;q<e.length;e.length===f||(0,A.i)(e),++q)s.ai(i+e[q])},
ke(a){var s,r,q,p,o,n,m,l,k,j=this,i=j.d
if(i.f===0)return null
j.eh()
s=t.t
r=A.b([],s)
for(q=j.r,p=q.length,o=0;o<q.length;q.length===p||(0,A.i)(q),++o){n=q[o]
m=n.c
l=m.b
if(l===0)continue
B.c.v(r,A.b([n.a,n.b,i.f,l],s))
for(k=0;k<m.b;++k){n=m.a
if(!(k<n.length))return A.a(n,k)
i.ai(n[k])}}s=A.to(i.b,0,i.e)
i=i.fU()
q=new Int32Array(A.N(j.f))
p=new Int32Array(A.N(r))
s.byteLength
return new A.jQ(j.a,p,a,j.e,q,s,i,i.BYTES_PER_ELEMENT)}}
A.nA.prototype={
$2(a,b){return B.b.N(this.a.d.ci(a,b),131072)},
$S:47}
A.iq.prototype={}
A.k1.prototype={
fV(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i=this,h=a.z.length===0?null:i.b
if(c!=null&&h!=null){s=i.ih(a,b,c,h,d)
if(s!=null)return s}r=A.qu(b)
q=a.Q?r.toUpperCase():r
p=A.rR(q,a.ax)
if(e&&a.fy&&!a.db&&A.Ag(q)){s=-p
for(o=A.AF(q),n=o.length,m=1+p,l=0;l<o.length;o.length===n||(0,A.i)(o),++l){k=o[l]
j=k.a
s+=k.b?m:i.ey(a,j,j,p,h)+p}return s}return i.ey(a,b,q,p,h)},
l2(a,b,c,d){return this.fV(a,b,c,d,!1)},
ey(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i,h
if(e!=null){s=e.du(a.z)
r=A.b([],t.t)
q=A.T(new A.ap(c),t.L.j("k.E"))
q=A.vw(q)
p=q.length
o=0
for(;o<q.length;q.length===p||(0,A.i)(q),++o){n=q[o]
if(n>=0)r.push(n)}if(!e.dG(s,A.aQ(r,0,null)))this.d=!0
else{q=r.length
p=e.x
l=0
k=0
o=0
for(;;){if(!(o<r.length)){m=!0
break}n=r[o]
j=p.ci(s,n)
if(j!=null){l+=j.r/24+d;++k}else{i=$.w8()
h=A.G(n)
if(!i.b.test(h)){m=!1
break}}r.length===q||(0,A.i)(r);++o}if(k>0&&m)return l-d
if(r.length===0)return 0}}r=this.e
q=r.h(0,b)
if(q==null){q=new A.k2(this,b,c,a,d).$0()
r.m(0,b,q)
r=q}else r=q
return r},
ih(a4,a5,a6,a7,a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1=null,a2=A.b([],t.t),a3=A.T(new A.ap(a5),t.L.j("k.E"))
a3=A.vw(a3)
s=a3.length
r=0
for(;r<a3.length;a3.length===s||(0,A.i)(a3),++r){q=a3[r]
if(q>=0)a2.push(q)}p=A.rR(A.qu(a5),a4.ax)
for(a3=a7.x,s=a4.Q,o=a4.z,n=t.j,m=t.N,l=0,k=0,j=0;i=a2.length,j<i;++j){h=a2[j]
if(h===57344&&j+1<i){++j
if(!(j<i))return A.a(a2,j)
k=a2[j]-57600
continue}i=a6.length
if(k<i){if(!(k>=0))return A.a(a6,k)
g=a6[k]}else g=a1
i=n.b(g)
if(i){f=A.ir(J.F(g,0))
if(f==null)f=a1
e=f==null?1:f}else e=1
if(h===57599){d=i&&J.J(g)>4?J.F(g,4):a1
if(typeof d=="string"){i=this.c.h(0,d)
c=i==null?a1:i.a}else c=a1
if(c!=null)l+=c*e/a8+p
continue}b=a7.du(i&&n.b(J.F(g,1))?J.bd(n.a(J.F(g,1)),m):o)
if(s){a=new A.ap(A.G(h).toUpperCase()).gn(0)
if(!a.k())A.Z(A.ai())
q=a.gl()}else q=h
if(!a7.dG(b,A.G(q))){this.d=!0
return a1}a0=a3.ci(b,q)
if(a0!=null)l+=(a0.r/24+p)*e}return l}}
A.k2.prototype={
$0(){var s,r=this,q=r.a.a
if(q==null)return new A.ap(r.b).gi(0)*0.55
s=r.d
s=A.vy(q,r.c,0,r.e,1.2,1/0,!0,s.z,s.x)
s=s==null?null:s.e
return s==null?new A.ap(r.b).gi(0)*0.55:s},
$S:37}
A.cG.prototype={}
A.qr.prototype={
$3$end(a,b,c){var s,r,q=a+":",p=b.length
if(c){s=p-2
if(!(s>=0))return A.a(b,s)
s=b[s]
r=p-1
if(!(r>=0))return A.a(b,r)
r=q+A.r(s)+":"+A.r(b[r])
q=r}else{if(0>=p)return A.a(b,0)
s=b[0]
if(1>=p)return A.a(b,1)
s=q+A.r(s)+":"+A.r(b[1])
q=s}return q},
$S:114}
A.oG.prototype={
$1(a){return Math.floor(a*2+0.5)/2},
$S:3}
A.oF.prototype={
$0(){var s=this.a.a
if(s!=null&&s.length>=4)this.b.push(new Float32Array(A.N(s)))},
$S:0}
A.nP.prototype={
$1(a){var s=this.a,r=a*2
if(!(r>=0&&r<s.length))return A.a(s,r)
return s[r]},
$S:4}
A.nQ.prototype={
$1(a){var s=this.a,r=a*2+1
if(!(r>=0&&r<s.length))return A.a(s,r)
return s[r]},
$S:4}
A.nO.prototype={
$4(a,b,c,d){var s=c-a,r=d-b
return Math.sqrt(s*s+r*r)},
$S:115}
A.hM.prototype={}
A.o0.prototype={
$2(a,b){return a+b},
$S:33}
A.i4.prototype={
dQ(a){var s,r=a-4
if(r<0||r>=this.b.length)throw A.h(B.bD)
s=this.b
if(!(r>=0&&r<s.length))return A.a(s,r)
return s[r]},
fC(a,b){var s,r,q,p,o,n=A.u(t.N,t.X)
for(s=this.a,r=a;r<b;r=o){if(!(r>=0&&r<s.length))return A.a(s,r)
q=this.dQ(s[r])
if(typeof q!="string")throw A.h(B.bC)
p=this.dI(r+1,b)
o=p.b
n.m(0,q,p.a)}return n},
dI(a,b){var s,r,q,p,o,n,m,l,k,j,i=this
if(a>=b)throw A.h(B.bF)
s=i.a
r=s.length
if(!(a>=0&&a<r))return A.a(s,a)
q=s[a]
if(0===q)return new A.f(!1,a+1)
if(1===q)return new A.f(!0,a+1)
if(2===q||3===q){p=a+1
if(p<b){if(!(p<r))return A.a(s,p)
o=s[p]
o=o<2||a+o>b}else o=!0
if(o)throw A.h(B.bv)
if(!(p<r))return A.a(s,p)
n=a+s[p]
if(q===2)return new A.f(i.fC(a+2,n),n)
m=[]
l=a+2
for(;l<n;l=j){k=i.dI(l,n)
j=k.b
m.push(k.a)}return new A.f(m,n)}return new A.f(i.dQ(q),a+1)}}
A.i3.prototype={
hn(a,b,c,d,e,f){var s,r,q=this,p=A.b([],t.q)
for(s=q.f.a.length,r=0;r<s;++r)p.push(new A.i2(q,r))
q.r!==$&&A.an()
q.r=p},
gaX(){var s=this.r
s===$&&A.e()
return s},
$iby:1,
gar(){return this.a},
gaW(){return this.b}}
A.i2.prototype={
ga2(){var s,r=this.a.f.a,q=this.b
if(!(q<r.length))return A.a(r,q)
s=r[q]
A:{if(0===s||3===s){r=1
break A}if(1===s||4===s){r=2
break A}r=3
break A}return r},
aU(a){var s,r,q,p,o,n,m=this,l=m.a,k=l.c,j=k!=null&&m.b<J.J(k.a)?k.$ti.y[1].a(J.F(k.a,m.b)):null,i=A.u(t.N,t.X)
if(j!=null)i.m(0,"$id",j)
for(s=l.d,r=m.b,l=l.e,q=0;q<s.length;++q){if(!(q<l.length))return A.a(l,q)
p=l[q]
o=J.l(p)
n=r<o.gi(p)?o.h(p,r):null
if(n!=null){if(!(q<s.length))return A.a(s,q)
i.m(0,s[q],n)}}return i},
bf(a){var s,r,q,p,o,n,m,l=this.a.f,k=l.b,j=l.d,i=this.b,h=j.length
if(!(i<h))return A.a(j,i)
s=j[i];++i
if(!(i<h))return A.a(j,i)
h=l.c
r=h.length
q=k.length
p=a.c
while(s<j[i]){p.push(a.b>>>1)
if(!(s>=0&&s<r))return A.a(h,s)
o=h[s];++s
if(!(s<r))return A.a(h,s)
for(;o<h[s];++o){n=o*2
if(!(n>=0&&n<q))return A.a(k,n)
m=k[n];++n
if(!(n<q))return A.a(k,n)
a.bz(m,k[n])}}p.push(a.b>>>1)},
$ici:1}
A.kD.prototype={}
A.mw.prototype={
bt(a){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=h.x
h.y.push(g.length>>>1)
for(s=h.f,r=s.length,q=h.e,p=h.r,o=p!=null,n=q==null,m=0;m<a;++m){l=h.z++
if(n){l*=2
if(!(l<r))return A.a(s,l)
g.push(s[l]);++l
if(!(l<r))return A.a(s,l)
g.push(s[l])}else{k=q.length
if(o){if(!(l<k))return A.a(q,l)
l=q[l]
if(!(l>=0&&l<r))return A.a(s,l)
j=s[l]
g.push(A.vc(j,p.y)-p.z)
g.push(A.vc(B.a.L(j,1),p.y)-p.z)}else{if(!(l<k))return A.a(q,l)
i=q[l]*2
if(!(i>=0&&i<r))return A.a(s,i)
g.push(s[i])
l=i+1
if(!(l<r))return A.a(s,l)
g.push(s[l])}}}},
de(a,b){var s,r,q
if(a==null||b>=a.length)s=0
else{s=a.length
if(!(b>=0&&b<s))return A.a(a,b)
r=a[b]
q=b-1
if(!(q>=0&&q<s))return A.a(a,q)
q=r-a[q]
s=q}return s},
eA(){var s=this
if(s.w)return s.de(s.d,s.at++)
return s.de(s.c,s.as)},
jT(){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=h.a,f=g.length,e=new Int32Array(f+1)
for(s=h.y,r=h.b,q=r!=null,p=h.d!=null,o=h.c!=null,n=0;n<f;++n){e[n]=s.length
switch(g[n]){case 0:h.bt(1)
if(q)++h.Q
if(o)++h.as
if(p)++h.at
break
case 3:m=h.Q++
if(!q||m>=r.length)l=0
else{k=r.length
if(!(m<k))return A.a(r,m)
j=r[m];--m
if(!(m>=0&&m<k))return A.a(r,m)
l=j-r[m]}h.bt(l)
h.as+=l
h.at+=l
break
case 1:l=h.eA();++h.as
h.bt(l)
if(q)++h.Q
break
case 2:h.eQ()
if(q)++h.Q
break
case 4:m=h.Q++
if(!q||m>=r.length)l=0
else{k=r.length
if(!(m<k))return A.a(r,m)
j=r[m];--m
if(!(m>=0&&m<k))return A.a(r,m)
l=j-r[m]}for(;l>0;--l){i=h.eA();++h.as
h.bt(i)}break
case 5:m=h.Q++
if(!q||m>=r.length)l=0
else{k=r.length
if(!(m<k))return A.a(r,m)
j=r[m];--m
if(!(m>=0&&m<k))return A.a(r,m)
l=j-r[m]}for(;l>0;--l)h.eQ()
break}}e[f]=s.length
f=h.x
s.push(f.length>>>1)
return new A.kD(g,new Int32Array(A.N(f)),new Int32Array(A.N(s)),e)},
eQ(){var s,r,q,p,o,n=this
for(s=n.de(n.c,n.as++),r=n.d;s>0;--s){q=n.at++
if(r==null||q>=r.length)q=0
else{p=r.length
if(!(q>=0&&q<p))return A.a(r,q)
o=r[q];--q
if(!(q>=0&&q<p))return A.a(r,q)
q=o-r[q]}n.bt(q)}}}
A.mx.prototype={
$1(a){return a===2||a===5},
$S:7}
A.kE.prototype={}
A.kC.prototype={
B(){var s,r,q,p,o,n,m,l
for(s=this.a,r=s.length,q=0,p=0;p<28;p+=7){o=this.b++
if(!(o<r))return A.a(s,o)
n=s[o]
q=(q|B.a.aq(n&127,p))>>>0
if(n<128)return q}for(m=268435456,l=4;l<10;++l){o=this.b++
if(!(o<r))return A.a(s,o)
n=s[o]
q+=(n&127)*m
if(n<128)return q
m*=128}throw A.h(B.a4)},
b_(){var s,r=this,q=r.B(),p=r.a,o=r.b
if(q>p.length-o)throw A.h(B.bw)
s=B.G.fw(A.ck(p,o,o+q),!0)
r.b+=q
return s}}
A.kF.prototype={}
A.ee.prototype={
h_(a){var s,r,q,p,o,n=this.r
if(!(a>=0&&a<n.length))return A.a(n,a)
s=n[a]
if(s!==B.aF)return s
r=this.f
q=a*2
p=r.length
if(!(q>=0&&q<p))return A.a(r,q)
o=r[q];++q
if(!(q<p))return A.a(r,q)
q=A.xs(this.a,o,r[q])
n[a]=q
return q},
$iby:1,
gar(){return this.b},
gaW(){return this.c},
gaX(){return this.e}}
A.im.prototype={
d1(){var s,r,q,p,o,n,m,l=this,k=l.d
if(k==null){k=A.u(t.N,t.X)
s=l.b
if(s!=null)k.m(0,"$id",s)
for(s=l.c,r=l.a,q=r.d,p=0;o=s.length,p<o;p+=2){n=s[p]
if(!(n<q.length))return A.a(q,n)
n=q[n]
m=p+1
if(!(m<o))return A.a(s,m)
k.m(0,n,r.h_(s[m]))}l.d=k}return k},
ek(a){var s,r,q=this.a.w.h(0,a)
if(q==null)return-1
for(s=this.c,r=s.length-2;r>=0;r-=2)if(s[r]===q)return s[r+1]
return-1},
h(a,b){var s,r=this,q=r.d
if(q!=null)return q.h(0,b)
if(J.j(b,"$id"))return r.b
s=r.ek(b)
return s<0?null:r.a.h_(s)},
H(a){var s=this.d
if(s!=null)return s.H(a)
return J.j(a,"$id")?this.b!=null:this.ek(a)>=0},
m(a,b,c){if(this.d==null&&b==="$id"&&c!=null)this.b=c
else this.d1().m(0,b,c)},
gZ(){var s=this.d1()
return new A.aC(s,A.C(s).j("aC<1>"))}}
A.ed.prototype={
aU(a){var s,r,q,p,o,n,m=this
t.dl.a(a)
s=A.b([],t.t)
r=new A.im(a,m.c,s)
q=m.e
p=new A.c0(m.a,m.d,q)
while(p.b<q){s.push(p.B())
s.push(p.B())}o=a.x
if(o===$){s=a.w
n=s.a===a.d.length&&!s.H("$id")
a.x!==$&&A.bb()
o=a.x=n}if(!o)r.d1()
return r},
bf(a){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=h.r,f=new A.c0(h.a,h.f,g),e=h.b===1
if(e)a.c.push(a.b>>>1)
for(s=!e,r=a.c,q=0,p=0;f.b<g;){o=f.B()
n=o&7
m=o>>>3
if(n===1)for(l=0;l<m;++l){k=f.B()
j=f.B()
i=k>>>1
q+=(k&1)===0?i:-i-1
i=j>>>1
p+=(j&1)===0?i:-i-1
if(s)r.push(a.b>>>1)
a.bz(q,p)}else if(n===2)for(l=0;l<m;++l){k=f.B()
j=f.B()
i=k>>>1
q+=(k&1)===0?i:-i-1
i=j>>>1
p+=(j&1)===0?i:-i-1
a.bz(q,p)}}r.push(a.b>>>1)},
$ici:1,
ga2(){return this.b}}
A.e_.prototype={
bz(a,b){var s,r,q=this,p=q.b,o=q.a,n=o.length
if(p+2>n){s=new Float64Array(n*2)
B.n.a_(s,0,p,o)
q.a=s
p=s}else p=o
o=q.b
n=q.b=o+1
p.$flags&2&&A.q(p)
r=p.length
if(!(o<r))return A.a(p,o)
p[o]=a
q.b=n+1
if(!(n<r))return A.a(p,n)
p[n]=b}}
A.c0.prototype={
B(){var s,r,q,p,o,n,m,l
for(s=this.a,r=s.length,q=0,p=0;p<28;p+=7){o=this.b++
if(!(o<r))return A.a(s,o)
n=s[o]
q=(q|B.a.aq(n&127,p))>>>0
if(n<128)return q}for(m=268435456,l=4;l<10;++l){o=this.b++
if(!(o<r))return A.a(s,o)
n=s[o]
q+=(n&127)*m
if(n<128)return q
m*=128}throw A.h(B.a4)},
ak(a){var s=this.B(),r=this.b
if(s>this.c-r)throw A.h(B.aM)
return s},
b_(){var s=this,r=s.ak(0),q=s.b,p=s.b=q+r,o=r<64,n=s.a,m=n.length,l=q
for(;;){if(!(o&&l<p))break
if(!(l<m))return A.a(n,l)
o=n[l]<128;++l}return o?A.aQ(n,q,p):B.G.cl(A.ck(n,q,p))},
V(a,b){var s,r=this
switch(b){case 0:r.B()
break
case 1:r.b+=8
break
case 2:s=r.ak(0)
r.b+=s
break
case 5:r.b+=4
break}}}
A.kR.prototype={
geW(){var s=this.a
return B.d.az(s,"http://")||B.d.az(s,"https://")},
cr(){var s=0,r=A.O(t.p),q,p=this,o
var $async$cr=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:s=3
return A.B(p.aQ(0,16384),$async$cr)
case 3:o=b
if(A.xH(o)){q=o
s=1
break}throw A.h(B.bu)
case 1:return A.L(q,r)}})
return A.M($async$cr,r)},
bq(){var s=0,r=A.O(t.p),q,p=2,o=[],n=this,m,l,k,j
var $async$bq=A.P(function(a,b){if(a===1){o.push(b)
s=p}for(;;)switch(s){case 0:p=4
s=7
return A.B(n.cr(),$async$bq)
case 7:l=b
q=l
s=1
break
p=2
s=6
break
case 4:p=3
j=o.pop()
l=n.d
s=8
return A.B(A.r7(l.a,"pmtiles://"+n.a),$async$bq)
case 8:m=b
if(m==null)throw j
q=m
s=1
break
s=6
break
case 3:s=2
break
case 6:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$bq,r)},
aC(a,b,c){return this.l3(a,b,c)},
l3(a,b,a0){var s=0,r=A.O(t.p),q,p=this,o,n,m,l,k,j,i,h,g,f,e,d,c
var $async$aC=A.P(function(a1,a2){if(a1===1)return A.K(a2,r)
for(;;)switch(s){case 0:s=3
return A.B(p.giR(),$async$aC)
case 3:e=a2
if(a<e.f||a>e.r){q=new Uint8Array(0)
s=1
break}o=A.xI(a,b,a0)
n=e.a
m=p.w,l=e.b,k=e.d,j=A.C(m).j("aC<1>"),i=0
case 4:if(!(i<4)){s=6
break}h=A.xG(n,o)
if(h==null){q=new Uint8Array(0)
s=1
break}g=h.b
s=g>0?7:8
break
case 7:if(o>=h.a+g){q=new Uint8Array(0)
s=1
break}d=A
s=9
return A.B(p.aQ(e.c+h.c,h.d),$async$aC)
case 9:q=d.ek(a2,e.e)
s=1
break
case 8:g=h.c
n=m.h(0,g)
s=n==null?10:11
break
case 10:d=A
c=A
s=13
return A.B(p.aQ(l+g,h.d),$async$aC)
case 13:s=12
return A.B(c.ek(a2,k),$async$aC)
case 12:n=d.tX(a2)
m.m(0,g,n)
case 11:if(m.a>48){f=new A.aC(m,j).gn(0)
if(!f.k())A.Z(A.ai())
m.U(0,f.gl())}case 5:++i
s=4
break
case 6:q=new Uint8Array(0)
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$aC,r)},
giR(){var s=this,r=s.r
return r==null?s.r=A.wY(s.b7(),new A.kU(s),t.iM,t.K):r},
b7(){var s=0,r=A.O(t.iM),q,p=this,o,n,m,l,k,j,i,h,g,f,e,d
var $async$b7=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:s=3
return A.B(p.bq(),$async$b7)
case 3:j=b
i=new A.kT(A.c8(j,0,null))
h=i.$1(8)
g=i.$1(16)
f=j.length
if(97>=f){q=A.a(j,97)
s=1
break}o=j[97]
n=h+g
e=A
d=A
s=n<=f?5:7
break
case 5:b=A.ck(j,h,n)
s=6
break
case 7:s=8
return A.B(p.aQ(h,g),$async$b7)
case 8:case 6:s=4
return A.B(d.ek(b,o),$async$b7)
case 4:n=e.tX(b)
m=i.$1(40)
i=i.$1(56)
if(98>=f){q=A.a(j,98)
s=1
break}l=j[98]
if(100>=f){q=A.a(j,100)
s=1
break}k=j[100]
if(101>=f){q=A.a(j,101)
s=1
break}q=new A.hW(n,m,i,o,l,k,j[101])
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$b7,r)},
aQ(a,b){return this.iZ(a,b)},
iZ(a,b){var s=0,r=A.O(t.p),q,p=this,o,n,m,l,k,j
var $async$aQ=A.P(function(c,d){if(c===1)return A.K(d,r)
for(;;)switch(s){case 0:if(!p.geW()){o=p.f
q=(o==null?p.f=new A.jg(p.a):o).kQ(a,b)
s=1
break}o=p.d
n=p.a
m=t.N
m=A.r4(p.c,m,m)
l=a+b
m.m(0,"range","bytes="+a+"-"+(l-1))
m.m(0,"accept-encoding","identity")
s=3
return A.B(o.dN(n,m,B.bq),$async$aQ)
case 3:k=d
o=k.a
if(o!==206&&o!==200)throw A.h(A.tD(o,n))
j=k.b
q=o===200&&j.length>b?A.ck(j,a,B.a.E(l,0,j.length)):j
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$aQ,r)}}
A.kU.prototype={
$2(a,b){this.a.r=null
A.tm(a,b)},
$S:116}
A.kT.prototype={
$1(a){var s=this.a
return s.getUint32(a,!0)+s.getUint32(a+4,!0)*4294967296},
$S:22}
A.kS.prototype={
$0(){var s,r,q,p,o,n,m,l
for(s=this.b,r=this.a,q=s.length,p=0,o=1,n=0;n<10;++n){m=r.a++
if(!(m<q))return A.a(s,m)
l=s[m]
p+=(l&127)*o
if(l<128)return p
o*=128}throw A.h(B.a4)},
$S:10}
A.hW.prototype={}
A.eB.prototype={
gi(a){return this.d}}
A.bY.prototype={}
A.mW.prototype={
bD(a){var s,r,q,p,o,n,m=this.a
m.push(a)
s=m.length
r=s-1
for(q=a.e;r>0;r=p){p=B.a.L(r-1,1)
if(!(p<s))return A.a(m,p)
o=m[p]
n=o.e
n===$&&A.e()
q===$&&A.e()
if(n>=q)break
if(!(r<s))return A.a(m,r)
m[r]=o}if(!(r>=0&&r<s))return A.a(m,r)
m[r]=a},
kM(){var s,r,q,p,o,n,m,l,k,j=this.a,i=B.c.gq(j)
if(0>=j.length)return A.a(j,-1)
s=j.pop()
r=j.length
if(r!==0){for(q=s.e,p=0;;p=k){o=p*2+1
n=o+1
q===$&&A.e()
if(o<r){m=j[o].e
m===$&&A.e()
m=m>q}else m=!1
if(m){if(!(o<r))return A.a(j,o)
m=j[o].e
m===$&&A.e()
l=m
k=o}else{l=q
k=p}if(n<r){m=j[n].e
m===$&&A.e()
m=m>l}else m=!1
if(m)k=n
if(k===p)break
if(!(k>=0&&k<r))return A.a(j,k)
m=j[k]
if(!(p>=0&&p<r))return A.a(j,p)
j[p]=m}if(!(p>=0&&p<r))return A.a(j,p)
j[p]=s}return i}}
A.ht.prototype={}
A.lZ.prototype={
$1(a){var s=t.f
return s.b(a)&&J.j(a.h(0,"type"),"geojson")&&s.b(a.h(0,"data"))},
$S:13}
A.hG.prototype={}
A.ml.prototype={}
A.mn.prototype={
$0(){var s,r=this.a,q=J.l(r),p=q.h(r,2)
p.toString
A.H(p)
s=q.h(r,3)
s.toString
A.H(s)
r=q.h(r,4)
r.toString
return new A.bh(p,s,A.H(r),0)},
$S:117}
A.mm.prototype={
$1(a){var s=J.F(this.a,a)
s.toString
return A.a1(s)},
$S:4}
A.bU.prototype={
av(){return"TileParts."+this.b}}
A.d6.prototype={
ao(){var s=this,r=s.c
return[s.a,"build",r.a,r.b,r.c,s.d,r.gaM(),s.b.a]}}
A.fv.prototype={}
A.fr.prototype={}
A.hD.prototype={}
A.dX.prototype={}
A.hC.prototype={}
A.fO.prototype={}
A.d9.prototype={
av(){return"ClusterQuestion."+this.b}}
A.fl.prototype={}
A.aK.prototype={}
A.hs.prototype={
ao(){return[this.a,"kept",this.b]}}
A.dO.prototype={
ao(){var s,r=this.b
A:{if(r==null){s=null
break A}if(r instanceof A.e1){s=A.b([r.a,r.b],t.G)
break A}s=A.b([A.r(r)],t.s)
break A}return[this.a,"read",s]}}
A.hv.prototype={
ao(){var s=this.b
return[this.a,"labels",A.b([s.a,s.b,s.c,s.gaM(),this.c.cv()],t.G)]}}
A.hu.prototype={}
A.hp.prototype={
ao(){return[this.a,"built",this.c.cv()]}}
A.hq.prototype={
p(a){return this.a}}
A.er.prototype={
ao(){var s=this.c
return[this.a,"failed",A.b([s.a,s.b,s.c],t.G)]}}
A.dW.prototype={
ao(){var s,r,q,p,o=A.b([],t.D)
for(s=this.b,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
o.push([p.a,p.b,p.c,p.d,p.e,p.f,p.r])}return[this.a,"found",o]}}
A.dL.prototype={
ao(){return[this.a,"zoom",this.b]}}
A.d8.prototype={
ao(){var s,r,q,p,o,n=A.b([],t.bo)
for(s=this.b,r=s.length,q=t.G,p=0;p<s.length;s.length===r||(0,A.i)(s),++p){o=s[p]
n.push(A.b([o.a,o.b,o.c],q))}return[this.a,"members",n]}}
A.fy.prototype={}
A.hr.prototype={}
A.q7.prototype={
$1(a){var s,r
if(a instanceof A.bF){s=this.a.ay
r=a.b
if(!(r>=0&&r<s.length))return A.a(s,r)
r=s[r].c===this.b
s=r}else s=!1
return s},
$S:118}
A.qy.prototype={
$2(a,b){var s=this.a
return s>=a&&s<b},
$S:20}
A.qx.prototype={
$1(a){var s=this.a.ch
if(!(a>=0&&a<s.length))return A.a(s,a)
s=s[a]
return s instanceof A.bF||s instanceof A.bN},
$S:7}
A.oB.prototype={
$2(a,b){var s=this
return a>=s.a&&a<=s.b&&b>=s.c&&b<=s.d},
$S:20}
A.oz.prototype={
$8(a,b,c,d,e,f,g,h){var s=new A.oA(),r=s.$6(e,f,g,h,a,b),q=s.$6(e,f,g,h,c,d),p=s.$6(a,b,c,d,e,f),o=s.$6(a,b,c,d,g,h)
return r>0!==q>0&&p>0!==o>0},
$S:119}
A.oA.prototype={
$6(a,b,c,d,e,f){return(c-a)*(f-b)-(d-b)*(e-a)},
$S:31}
A.qD.prototype={
$3(a8,a9,b0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4=this,a5=a4.a,a6=a9*2,a7=a5.length
if(!(a6<a7))return A.a(a5,a6)
s=a5[a6];++a6
if(!(a6<a7))return A.a(a5,a6)
r=a5[a6]
a6=a8*2
if(!(a6>=0&&a6<a7))return A.a(a5,a6)
q=a5[a6]-s;++a6
if(!(a6<a7))return A.a(a5,a6)
p=a5[a6]-r
a6=b0*2
if(!(a6<a7))return A.a(a5,a6)
o=a5[a6]-s;++a6
if(!(a6<a7))return A.a(a5,a6)
n=a5[a6]-r
m=Math.sqrt(q*q+p*p)
l=Math.sqrt(o*o+n*n)
if(m<0.000001||l<0.000001){a5=a4.b
a5.push(s)
a5.push(r)
return}q/=m
p/=m
o/=l
n/=l
k=q*o+p*n
if(Math.abs(k)>Math.cos(0.08726646259971647)){a5=a4.b
a5.push(s)
a5.push(r)
return}j=Math.min(a4.c,Math.min(m*0.2,l*0.2))
i=q+o
h=p+n
g=Math.sqrt(i*i+h*h)
f=j/Math.sqrt((1+k)/2)/g
i=s+i*f
h=r+h*f
e=s+q*j-i
d=r+p*j-h
c=s+o*j-i
b=r+n*j-h
a=Math.atan2(e*b-d*c,e*c+d*b)
a0=Math.max(2,B.b.am(Math.abs(a)/0.5235987755982988-0.000001))
for(a5=a4.b,a1=0;a1<=a0;++a1){a2=a*a1/a0
a9=Math.cos(a2)
a3=Math.sin(a2)
a5.push(i+e*a9-d*a3)
a5.push(h+e*a3+d*a9)}},
$S:28}
A.qK.prototype={
$3(a,b,c){var s,r,q,p,o,n,m,l,k,j,i=this.a,h=a*2,g=i.length
if(!(h<g))return A.a(i,h)
s=i[h];++h
if(!(h<g))return A.a(i,h)
r=i[h]
h=b*2
if(!(h>=0&&h<g))return A.a(i,h)
q=i[h];++h
if(!(h<g))return A.a(i,h)
p=i[h]
o=Math.sqrt(s*s+r*r)
n=Math.sqrt(q*q+p*p)
h=Math.cos(0.6108652381980153)
if(n>0&&!(s*q+r*p<h*o*n)&&o<2*n)if(n>=2*o){m=p
l=q}else{l=s+q
m=r+p}else{m=r
l=s}k=Math.sqrt(l*l+m*m)
i=this.b
h=k===0
g=h?0:l/k
i.$flags&2&&A.q(i)
j=i.length
if(!(c<j))return A.a(i,c)
i[c]=g
g=c+1
h=h?0:m/k
if(!(g<j))return A.a(i,g)
i[g]=h},
$S:28}
A.di.prototype={
av(){return"LineJoin."+this.b}}
A.e8.prototype={
av(){return"LineCap."+this.b}}
A.bi.prototype={
av(){return"_Join."+this.b}}
A.eb.prototype={}
A.fx.prototype={
gh1(){return B.a.u(this.d.b,2)},
ct(a){var s=B.a.u(this.d.b,2)
if(s>0&&s+a>16e3)this.cV()},
dF(a,b){var s=this.d
s.a9(a,b)
return B.a.u(s.b,2)-1},
cD(a,b,c,d,e,f,g,h,i){var s=this,r=s.d
r.a9(a,b)
s.e.a9(c,d)
if(s.b)s.f.a9(f,g)
if(s.c)s.r.a9(h,i)
return B.a.u(r.b,2)-1},
ab(a,b,c){var s=this.w
s.A(0,a)
s.A(0,b)
s.A(0,c)
return s},
fB(a,b){},
cV(){var s,r,q,p,o,n,m=this,l=m.a
if(l&&(B.a.u(m.d.b,2)&1)===1)m.cD(0,0,0,0,2,0,0,0,0)
s=m.w
if(s.b!==0){r=m.d
r=new Float32Array(A.N(A.aH(r.a,0,r.b)))
if(l){l=m.e
l=new Float32Array(A.N(A.aH(l.a,0,l.b)))}else l=null
q=new Uint16Array(A.N(B.q.I(s.a,0,s.b)))
if(m.b){p=m.f
p=new Float32Array(A.N(A.aH(p.a,0,p.b)))}else p=null
if(m.c){o=m.r
o=new Float32Array(A.N(A.aH(o.a,0,o.b)))}else o=null
m.x.push(new A.eb(r,l,q,p,o))}for(l=[m.d,m.e,m.f,m.r],r=l.length,n=0;n<r;++n)l[n].b=0
s.b=0}}
A.dY.prototype={
ce(a2,a3,a4,a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=this,a0=a.a,a1=a4-a3
if(a1<3||a1>65e3)return
s=A.aH(a2,a3*2,a4*2)
r=!a.b
if(!r||a.c){q=a.i_(s,a5)
s=q.a
a5=q.b
a1=s.length/2|0
if(a1<3||a1>65e3)return}p=A.tl(s,a5)
if(p.length===0)return
o=!r||a.c?a.iW(s,p):B.cn
a0.ct(a1+o.length)
n=a0.gh1()
for(r=s.length,m=0;m<a1;++m){l=m*2
if(!(l<r))return A.a(s,l)
k=s[l];++l
if(!(l<r))return A.a(s,l)
a0.dF(k,s[l])}for(j=0;l=j+2,k=p.length,l<k;j+=3){if(!(j<k))return A.a(p,j)
i=p[j]
h=j+1
if(!(h<k))return A.a(p,h)
a0.ab(n+i,n+p[h],n+p[l])}for(g=0;l=a5.length,g<=l;++g){if(g===0)f=0
else{k=g-1
if(!(k>=0))return A.a(a5,k)
f=a5[k]}e=g<l?a5[g]:a1
for(m=f;m<e;m=d){d=m+1
l=d<e?d:f
a0.fB(n+m,n+l)}}for(l=o.length,c=0;c<o.length;o.length===l||(0,A.i)(o),++c){k=o[c]
d=k.a
b=k.b
i=d*2
if(!(i>=0&&i<r))return A.a(s,i)
i=s[i]
h=b*2
if(!(h>=0&&h<r))return A.a(s,h)
a0.ab(n+d,n+b,a0.dF((i+s[h])/2,k.c))}},
i_(a,b){var s,r,q,p,o,n,m,l,k,j,i=t.n,h=A.b([],i),g=A.b([],t.t),f=a.length,e=f/2|0
for(s=this.c,r=this.b,q=0;p=b.length,q<=p;++q){o=q===0
if(o)n=0
else{m=q-1
if(!(m>=0))return A.a(b,m)
n=b[m]}l=q<p?b[q]:e
p=A.b([],i)
for(k=n*2,m=l*2;k<m;++k){if(!(k>=0&&k<f))return A.a(a,k)
p.push(a[k])}j=r?A.tn(p,0,!0):p
if(s)j=A.tn(j,4096,!1)
if(j.length<6){if(o)return new A.f(new Float64Array(0),B.P)
continue}if(q>0)g.push(h.length/2|0)
B.c.v(h,j)}return new A.f(new Float64Array(A.N(h)),g)},
iW(a,b){var s,r,q,p,o,n,m,l,k,j,i=A.b([],t.oZ)
for(s=this.c,r=this.b,q=a.length,p=0;p+2<b.length;p+=3)for(o=0;o<3;){n=p+o
m=b.length
if(!(n<m))return A.a(b,n)
l=b[n];++o
n=p+o%3
if(!(n<m))return A.a(b,n)
k=b[n]
n=l*2+1
if(!(n>=0&&n<q))return A.a(a,n)
j=a[n]
n=k*2+1
if(!(n>=0&&n<q))return A.a(a,n)
if(j!==a[n])continue
if(r&&j===0)i.push(new A.Q(l,k,-32768))
if(s&&j===4096)i.push(new A.Q(l,k,32767))}return i}}
A.jh.prototype={
$1(a){var s=this.b
return this.a?a>=s:a<=s},
$S:21}
A.e9.prototype={
by(g0,g1,g2,g3,g4,g5,g6,g7,g8,g9,h0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9,d0,d1,d2,d3,d4,d5,d6,d7,d8,d9,e0,e1,e2,e3,e4,e5,e6,e7,e8,e9,f0,f1,f2,f3,f4,f5,f6,f7,f8,f9=this
if(g6==null)g6=f9.b
f9.z=g7==null?2:g7
f9.Q=g8==null?1.05:g8
s=g2-g1
if(s<2)return
if(s>1800){r=g1+1800-1
s=g9==null
q=0
if(!s)for(p=g1+1,o=g0.length;p<=r;++p){n=p*2
if(!(n>=0&&n<o))return A.a(g0,n)
m=g0[n]
l=n-2
if(!(l>=0&&l<o))return A.a(g0,l)
k=m-g0[l]
l=n+1
if(!(l<o))return A.a(g0,l)
l=g0[l];--n
if(!(n>=0&&n<o))return A.a(g0,n)
j=l-g0[n]
q+=Math.sqrt(k*k+j*j)}f9.cd(g0,g1,r+1,g3,g4,g6,g7,g8,g9,h0)
f9.cd(g0,r,g2,g3,g4,g6,g7,g8,s?null:g9+q*h0,h0)
return}f9.r=g9
f9.w=h0
o=f9.at
if(s*2>o.length)s=f9.at=new Float64Array(s*4)
else s=o
i=g3*g3
for(o=s.$flags|0,n=g0.length,m=s.length,l=g2-1,p=g1,h=0;p<g2;++p){g=p*2
if(!(g>=0&&g<n))return A.a(g0,g)
f=g0[g];++g
if(!(g<n))return A.a(g0,g)
e=g0[g]
if(h>0){g=h*2
d=g-2
if(!(d>=0&&d<m))return A.a(s,d)
k=f-s[d];--g
if(!(g>=0&&g<m))return A.a(s,g)
j=e-s[g]
c=k*k+j*j
if(c!==0)g=c<i&&p!==l
else g=!0
if(g)continue}g=h*2
o&2&&A.q(s)
if(!(g<m))return A.a(s,g)
s[g]=f;++g
if(!(g<m))return A.a(s,g)
s[g]=e;++h}if(h<2)return
f9.a.ct(h*32+18)
f9.f=0
f9.ax=f9.ay=-1
if(g5){for(;;){n=!1
if(h>2){l=h*2
g=l-2
if(!(g>=0&&g<m))return A.a(s,g)
g=s[g]
if(0>=m)return A.a(s,0)
if(g===s[0]){n=l-1
if(!(n>=0&&n<m))return A.a(s,n)
n=s[n]
if(1>=m)return A.a(s,1)
n=n===s[1]}}if(!n)break;--h}if(h<3)return
n=h*2
if(0>=m)return A.a(s,0)
l=s[0]
o&2&&A.q(s)
if(!(n>=0&&n<m))return A.a(s,n)
s[n]=l;++n
if(1>=m)return A.a(s,1)
l=s[1]
if(!(n<m))return A.a(s,n)
s[n]=l;++h}b=g6===B.ap?1.05:f9.z
a=f9.Q
a0=h-1
if(g5){o=a0*2
n=o-2
if(!(n>=0&&n<m))return A.a(s,n)
a1=s[n];--o
if(!(o>=0&&o<m))return A.a(s,o)
a2=s[o]
if(0>=m)return A.a(s,0)
o=s[0]
if(1>=m)return A.a(s,1)
a3=A.tP(a1,a2,o,s[1])
a4=a3.a
a5=a3.b}else{a1=0
a2=0
a4=0
a5=0}for(o=g4===B.ao,n=g4===B.an,l=g6.a,g=g6===B.bQ,a6=g5,a7=a6,a8=0,a9=0,b0=!1,b1=0,b2=0,p=0;p<h;++p,a7=!0,a6=!0){d=p<a0
b3=d||g5
if(d){b4=p*2+2
if(!(b4<m))return A.a(s,b4)
b5=s[b4]}else{if(2>=m)return A.a(s,2)
b5=s[2]}if(d){b4=p*2+3
if(!(b4<m))return A.a(s,b4)
b6=s[b4]}else{if(3>=m)return A.a(s,3)
b6=s[3]}if(a6){b2=a5
b1=a4}if(a7){a9=a2
a8=a1
b0=!0}b4=p*2
if(!(b4<m))return A.a(s,b4)
a1=s[b4];++b4
if(!(b4<m))return A.a(s,b4)
a2=s[b4]
if(b3){b7=A.tP(a1,a2,b5,b6)
a4=b7.a
a5=b7.b}else{a5=b2
a4=b1}if(!a6){b2=a5
b1=a4}b8=b1+a4
b9=b2+a5
b4=b8*b8+b9*b9
c0=Math.sqrt(b4)
if(c0>0){b8/=c0
b9/=c0}c1=b1*a4+b2*a5
c2=b8*a4+b9*a5
c3=c2!==0?1/c2:1/0
c4=Math.sqrt(Math.max(0,2-2*c2))
c5=c2<$.vP()&&b0&&b3
c6=b1*a5-b2*a4>0
c7=Math.min(c3,2)
c8=b8*c7
c9=b9*c7
d0=B.b.E((c3-3)/5,0,1)
if(c5&&p>0){d1=a1-a8
d2=a2-a9
d3=Math.sqrt(d1*d1+d2*d2)
if(d3>240){d4=120/d3
d5=a1-B.b.P(d1*d4)
d6=a2-B.b.P(d2*d4)
k=d5-a8
j=d6-a9
f9.f=f9.f+Math.sqrt(k*k+j*j)
f9.ah(d5,d6,b1,b2,0,0,b1,b2)
a9=d6
a8=d5}}d7=b0&&b3
if(d7)if(g)d8=B.ay
else{if(!(l<8))return A.a(B.aR,l)
d9=B.aR[l]
d8=d9}else if(g5)d8=B.ai
else{if(n)d9=B.af
else d9=o?B.aA:B.ai
d8=d9}if(d7&&d8===B.af)if(c3<a)d8=B.a_
else if(c3<=2)d8=B.ah
if(d8===B.a_&&c3>b)d8=B.ag
if(d8===B.ag){if(c3>2)d8=B.az
if(c3<b)d8=B.a_}if(b0){k=a1-a8
j=a2-a9
f9.f=f9.f+Math.sqrt(k*k+j*j)}A:{if(B.a_===d8){f9.ah(a1,a2,b8*c3,b9*c3,0,0,c8,c9)
break A}if(B.az===d8){if(c3>100){e0=-a4
e1=-a5}else{k=b1-a4
j=b2-a5
b4=Math.sqrt(b4)
c4=Math.sqrt(k*k+j*j)
d9=c6?-1:1
d4=c3*b4/c4*d9
e0=-b9*d4
e1=b8*d4}f9.ah(a1,a2,e0,e1,0,0,c8+(e0-c8)*d0,c9+(e1-c9)*d0)
b4=-e0
c4=-e1
f9.ah(a1,a2,b4,c4,0,0,c8+(b4-c8)*d0,c9+(c4-c9)*d0)
break A}if(B.ag===d8||B.ah===d8){e2=-Math.sqrt(c3*c3-1)
e3=c6?e2:0
e4=c6?0:e2
if(b0)f9.ah(a1,a2,b1,b2,e3,e4,c8,c9)
if(d8===B.ah){e5=B.b.M(2*c4*180/3.141592653589793/20)
for(b4=a4-b1,c4=a5-b2,e6=1.0904+c1*(-3.2452+c1*(3.55645-c1*1.43519)),e7=0.848013+c1*(-1.06021+c1*0.215638),d9=-c8,e8=-c9,e9=1;e9<e5;++e9){f0=e9/e5
if(f0!==0.5){f1=f0-0.5
f0+=f0*f1*(f0-1)*(e6*f1*f1+e7)}f2=b4*f0+b1
f3=c4*f0+b2
f4=Math.sqrt(f2*f2+f3*f3)
d4=(c6?-1:1)/f4
f9.d=c6?d9:c8
f9.e=c6?e8:c9
f5=c6?1:0
f9.bx(f9.aS(a1,a2,f2*d4,f3*d4,f5),c6)}}if(b3)f9.ah(a1,a2,a4,a5,-e3,-e4,c8,c9)
break A}if(B.ai===d8){if(!b0)f9.eN(a1,a2,b8,b9,c8,c9,!1)
f9.ah(a1,a2,b8,b9,0,0,c8,c9)
if(b0)f9.eN(a1,a2,b8,b9,c8,c9,!0)
break A}if(B.aA===d8){d4=b0?1:-1
f9.ah(a1,a2,b8,b9,d4,d4,c8,c9)
break A}if(B.ay===d8){f9.ah(a1,a2,b1,b2,0,0,b1,b2)
f9.ax=f9.ay=-1
f9.ah(a1,a2,a4,a5,0,0,a4,a5)
break A}if(B.af===d8){if(b0){f6=c8+(b1-c8)*d0
f7=c9+(b2-c9)*d0
f9.ah(a1,a2,b1,b2,0,0,f6,f7)
f9.d=f6
f9.e=f7
f9.ej(a1,a2,b1,b2,3.141592653589793,-1)}if(b3){f6=c8+(a4-c8)*d0
f7=c9+(a5-c9)*d0
f9.d=f6
f9.e=f7
f9.ej(a1,a2,a4,a5,3.141592653589793,1)
f9.ax=f9.ay=-1
f9.ah(a1,a2,a4,a5,0,0,f6,f7)}}}if(c5&&d){d1=b5-a1
d2=b6-a2
f8=Math.sqrt(d1*d1+d2*d2)
if(f8>240){d4=120/f8
d5=a1+B.b.P(d1*d4)
d6=a2+B.b.P(d2*d4)
k=d5-a1
j=d6-a2
f9.f=f9.f+Math.sqrt(k*k+j*j)
f9.ah(d5,d6,a4,a5,0,0,a4,a5)
a2=d6
a1=d5}}}},
cd(a,b,c,d,e,f,g,h,i,j){return this.by(a,b,c,d,e,!1,f,g,h,i,j)},
bx(a,b){var s=this,r=s.ax
if(r>=0&&s.ay>=0)s.a.ab(r,a,s.ay)
if(b)s.ay=a
else s.ax=a},
eN(a,b,c,d,e,f,g){var s,r=this
r.d=e
r.e=f
r.bx(r.aT(a,b,c,d,0,g?3:4),!1)
s=g?5:6
r.bx(r.aT(a,b,-c,-d,1,s),!0)},
ah(a,b,c,d,e,f,g,h){var s=this
s.d=g
s.e=h
s.bx(s.aS(a,b,c+d*e,d-c*e,0),!1)
s.bx(s.aS(a,b,-c+d*f,-d-c*f,1),!0)},
ej(a,b,c,d,e,f){var s,r,q,p,o,n,m,l=this,k=l.c?0:0.5,j=l.aT(a,b,0,0,0.5,2),i=Math.max(1,B.b.am(e/0.5235987755982988)),h=e/i*f,g=1/Math.cos(h/2)
l.aT(a,b,c,d,k,2)
for(s=0;s<i;++s){r=h*(s+0.5)
q=Math.cos(r)*g
p=Math.sin(r)*g
l.aT(a,b,c*q-d*p,c*p+d*q,k,2)}o=e*f
q=Math.cos(o)
p=Math.sin(o)
l.aT(a,b,c*q-d*p,c*p+d*q,k,2)
for(o=l.a,n=j+1,m=j+2,s=0;s<=i;++s)o.ab(j,n+s,m+s)},
aT(a,b,c,d,e,f){var s,r,q,p,o=this,n=o.r
if(f==null)s=e<0.5?0:1
else s=f
r=n==null
q=o.f
p=r?q:(n+q*o.w)*256
r=r?e:q
return o.a.cD(a,b,c,d,s,p,r,o.d,o.e)},
aS(a,b,c,d,e){return this.aT(a,b,c,d,e,null)},
jM(a1,a2,a3){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=this
if(a3-a2<2)return
a0.d=a0.e=a0.f=0
a0.r=null
for(s=a0.a,r=a1.length,q=a2;p=q+1,p<a3;q=p){o=q*2
if(!(o>=0&&o<r))return A.a(a1,o)
n=a1[o]
m=o+1
if(!(m<r))return A.a(a1,m)
l=a1[m]
m=o+2
if(!(m<r))return A.a(a1,m)
k=a1[m]
o+=3
if(!(o<r))return A.a(a1,o)
j=a1[o]
i=k-n
h=j-l
g=Math.sqrt(i*i+h*h)
if(g===0)continue
f=-h/g
e=i/g
s.ct(4)
d=a0.aS(n,l,f,e,0)
o=-f
m=-e
c=a0.aS(n,l,o,m,1)
b=a0.aS(k,j,f,e,0)
a=a0.aS(k,j,o,m,1)
s.ab(d,c,b)
s.ab(c,a,b)}}}
A.lC.prototype={
hj(a,b,c,d,e){var s,r,q,p,o,n,m,l,k=this
for(s=k.c,r=s.ay,q=k.w,p=k.d,o=t.t,n=0;n<r.length;++n){m=r[n]
if(m.c!==p)continue
m=m.d
l=q.h(0,m)
if(l==null){l=A.b([],o)
q.m(0,m,l)
m=l}else m=l
m.push(n)}for(s=s.CW,r=k.x,n=0;n<s.length;++n){q=s[n].b
if(q.b!==p)continue
q=q.c
m=r.h(0,q)
if(m==null){m=A.b([],o)
r.m(0,q,m)
q=m}else q=m
q.push(n)}},
gb6(){var s=this,r=s.a
return r===$?s.a=new A.k1(s.e,s.f,B.cN,A.u(t.N,t.i)):r},
jq(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=this.e
if(f==null)return
for(s=a.length,r=this.c.CW,q=0;q<a.length;a.length===s||(0,A.i)(a),++q){p=a[q]
o=p.a
if(o<0||p.c.length===0)continue
if(!(o>=0&&o<r.length))return A.a(r,o)
n=r[o]
m=A.qu(p.c)
l=n.Q?m.toUpperCase():m
k=A.A7(new A.ap(l))
j=p.f!=null
o=A.rR(l,n.ax)
i=n.ay
if(i==null)i=1.15
h=j?60:n.k3
switch(n.ch.a){case 0:g=k?1:-1
break
case 1:g=k?-1:1
break
case 4:g=k?1:-1
break
case 5:g=k?-1:1
break
default:g=0
break}p.as=A.vy(f,l,g,o,i,h,j,n.z,n.x)}},
jU(e7,e8,e9,f0,f1,f2,f3){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9,d0,d1,d2,d3,d4=this,d5=null,d6={},d7=d4.c,d8=d7.ay,d9=t.nF,e0=A.aa(d8.length,d5,!1,d9),e1=t.N,e2=t.S,e3=A.aa(d8.length,0,!1,e2),e4=A.aa(d8.length,d5,!1,d9),e5=A.b([],t.l),e6=A.b([],t.e)
d9=t.aB
s=A.u(e2,d9)
r=A.u(e2,d9)
q=A.u(e2,t.lc)
p=e8>=e9
o=p?0.75:2
d9=d7.f
n=d9.fn(e8)?B.a.da(512,Math.min(e8,30)):0
m=n>0?4096/n:0
l=p?0:2
k=f0>e8?f0:e8
j=B.a.a8(1,k-e8)
d4.ay=j
i=k+d7.db
d4.gb6().d=!1
h=new A.lL(i,p)
g=d4.y
g.a=i
f=A.ul()
d6.a=!1
d6.b=d6.c=1
e=new A.lM(d6,d4,f)
d=new A.lS(d6,d4,e)
c=new A.lT(d6,d4,f,g,new A.lR(d6,d4,d,g,f,q,e8,f3),new A.lN(e0,e5,g,A.u(e1,t.dr),e3,e4),e,l,d,new A.lJ(d4,f),new A.lU(d6,d4,f,m,o,g))
b=new A.lP(d4,g,f,d,e6,i,j,s,r)
g.w=new A.lO(d6,d4,e,e8,f2,f3)
for(e2=J.D(e7),a=t.t,a0=t.jE,a1=d4.d,a2=d7.cx,a3=f1===B.b5,a4=!a3,a5=d7.CW,a6=d4.x,a7=f1!==B.ad,a8=f1===B.ae,a9=d4.w;e2.k();){b0=e2.gl()
b1=A.b([],a)
b2=a9.h(0,b0.gar())
if(b2==null)b2=B.P
b3=b2.length
b4=0
for(;b4<b2.length;b2.length===b3||(0,A.i)(b2),++b4){b5=b2[b4]
if(!(b5>=0&&b5<d8.length))return A.a(d8,b5)
b6=d8[b5]
if(b6.a==null)b7=!a7||a8
else b7=!a7||a3
if(b7&&h.$2(b6.cx,b6.cy))b1.push(b5)}b2=A.b([],a)
b3=a6.h(0,b0.gar())
if(b3==null)b3=B.P
b6=b3.length
b4=0
for(;b4<b3.length;b3.length===b6||(0,A.i)(b3),++b4){b8=b3[b4]
if(a4){if(!(b8>=0&&b8<a5.length))return A.a(a5,b8)
b7=a5[b8].b
b7=h.$2(b7.z,b7.Q)}else b7=!1
if(b7)b2.push(b8)}if(b1.length===0&&b2.length===0)continue
b9=4096/b0.gaW()
b3=a2.length
if(a1<b3){if(!(a1>=0))return A.a(a2,a1)
c0=a2[a1]}else c0=d5
c1=c0==null||c0 instanceof A.bJ?d5:c0.dz(b0.gar())
b3=b0.gaX()
b6=A.b([],a)
for(b7=b1.length,b4=0;b4<b1.length;b1.length===b7||(0,A.i)(b1),++b4){b5=b1[b4]
if(!(b5>=0&&b5<d8.length))return A.a(d8,b5)
if(d8[b5].b==null)b6.push(b5)}b2=A.b([new A.Q(b3,b6,b2)],a0)
for(b3=b1.length,b4=0;b4<b1.length;b1.length===b3||(0,A.i)(b1),++b4){b5=b1[b4]
if(!(b5>=0&&b5<d8.length))return A.a(d8,b5)
c2=d8[b5].b
if(c2!=null)b2.push(new A.Q(d4.hF(b0,c2,c1),A.b([b5],a),B.P))}for(b1=b2.length,b3=c1!=null,b4=0;b4<b2.length;b2.length===b1||(0,A.i)(b2),++b4){b6=b2[b4]
c3=b6.b
c4=b6.c
for(b6=J.D(b6.a),b7=J.S(c4),c5=J.S(c3);b6.k();){c6=b6.gl()
f.b=c6
c7=c6.aU(b0)
if(b3&&c7.h(0,c1)!=null)c7.m(0,"$id",c7.h(0,c1))
g.b=c7
c6=f.b
if(c6===f)A.Z(A.h1(""))
switch(c6.ga2()){case 1:c6="Point"
break
case 2:c6="LineString"
break
default:c6="Polygon"
break}g.c=c6
d6.a=!1
d6.c=d6.b=b9
for(c6=c5.gn(c3);c6.k();)c.$1(c6.gl())
for(c6=b7.gn(c4);c6.k();)b.$1(c6.gl())}}}for(d8=new A.bO(r,r.$ti.j("bO<1,2>")).gn(0),e2=t.nE;d8.k();){c8={}
a=d8.d
a.toString
c8.a=null
c8.a=a.a
c9=A.u(e1,e2)
for(a=A.vz(a.b),a0=a.length,b4=0;b4<a.length;a.length===a0||(0,A.i)(a),++b4){d0=a[b4]
A.rI(d0.x,!1,d0.f,d0.e,d0.r,d4.ay,new A.lH(c8,c9,d0,e6),d0.d,!0)}}for(d8=new A.bO(s,s.$ti.j("bO<1,2>")).gn(0);d8.k();){a=d8.d
d1=a.a
c9=A.u(e1,e2)
for(a=A.vz(a.b),a0=a.length,b4=0;b4<a.length;a.length===a0||(0,A.i)(a),++b4)B.c.v(e6,d4.iC(d1,a[b4],c9))}B.c.au(e5,new A.lI())
d2=f3===0
d3=f3===B.a.a8(1,e8)-1
d4.jq(e6)
d8=d4.r?B.aq:d4.iI(e5,d2,d3)
e1=A.b([],t.dY)
for(e2=new A.bP(q,q.r,q.e),a=e8-4,a0=e8+1;e2.k();){a1=e2.d
a2=d9.bJ(a)>0||d9.bJ(a0)>0?Math.max(B.a.da(128,Math.min(e8,30)),2):0
a2=a1.kf(a2,d4.r)
if(a2!=null)e1.push(a2)}if(d4.r)d7=A.x6(d7,e5,d9.fn(e8)?Math.max(B.a.da(128,Math.min(e8,30)),2):0,d2,d3,i)
else d7=d5
return new A.c7(d7,d8,e6,e1)},
iI(a,b,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=A.b([],t.hD)
for(s=a.length,r=t.bw,q=this.c.ay,p=0;p<a.length;a.length===s||(0,A.i)(a),++p){o=a[p]
n=o.a
if(!(n>=0&&n<q.length))return A.a(q,n)
m=q[n]
l=m.f
if(l===B.M){l=A.b([],r)
k=o.c
j=k.b
if(j!==0){k=new Float32Array(A.N(A.aH(k.a,0,j)))
l.push(new A.eb(k,null,new Uint16Array(0),null,null))}i=l}else{k=new Float64Array(256)
j=new Float64Array(256)
h=new Float64Array(256)
g=new Float64Array(256)
f=new Uint32Array(256)
i=A.b([],r)
e=new A.fx(l===B.F,m.w,m.y,new A.ac(k),new A.ac(j),new A.ac(h),new A.ac(g),new A.df(f),i)
o.dE(e,m,b,a0)
e.cV()}for(l=i.length,k=o.b,d=0;d<i.length;i.length===l||(0,A.i)(i),++d)c.push(new A.ft(n,i[d],k))}return c},
hF(a,b,c){var s,r,q,p,o=a.gaX(),n=A.tR(o.length,new A.lE(this,o,a,c,b),t.i),m=o.length,l=J.tF(m,t.S)
for(s=0;s<m;++s)l[s]=s
B.c.au(l,new A.lF(n))
r=A.b([],t.q)
for(q=l.length,p=0;p<l.length;l.length===q||(0,A.i)(l),++p){s=l[p]
if(!(s<o.length))return A.a(o,s)
r.push(o[s])}return r},
jm(a){var s,r,q,p,o=this.z,n=o.a
for(o=o.b,s=n.length,r=n.$flags|0,q=0;q<o;++q){if(!(q<s))return A.a(n,q)
p=n[q]
r&2&&A.q(n)
n[q]=p*a}},
hu(b2,b3,b4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6=this,a7={},a8=a6.z,a9=a8.a,b0=a8.b,b1=a6.at
if(b0>b1.length)b0=a6.at=new Float64Array(b0*2)
else b0=b1
s=b4*b4
r=s*4
a7.a=0
a7.b=-1
b1=a6.ax
B.c.S(b1)
q=new A.lD(a7,a6,b2,b0)
for(a8=a8.c,p=b0.$flags|0,o=a9.length,n=b0.length,m=0;m<a8.length-1;){l=a8[m];++m
k=a8[m]
j=a7.a
for(i=j,h=l;h<k;++h){g=h*2
if(!(g<o))return A.a(a9,g)
f=a9[g]*b3;++g
if(!(g<o))return A.a(a9,g)
e=a9[g]*b3
if(i>j){g=i*2
d=g-2
if(!(d>=0&&d<n))return A.a(b0,d)
c=f-b0[d];--g
if(!(g>=0&&g<n))return A.a(b0,g)
b=e-b0[g]
a=c*c+b*b
if(a===0||a<s)continue}g=i*2
p&2&&A.q(b0)
if(!(g<n))return A.a(b0,g)
b0[g]=f;++g
if(!(g<n))return A.a(b0,g)
b0[g]=e
a0=i+1
a7.a=a0
i=a0}a1=i-j
a2=0
if(a1>=3){g=i*2
d=g-2
if(!(d>=0&&d<n))return A.a(b0,d)
a3=b0[d];--g
if(!(g>=0&&g<n))return A.a(b0,g)
a4=b0[g]
for(h=j;h<i;++h,a4=e,a3=f){g=h*2
if(!(g<n))return A.a(b0,g)
f=b0[g];++g
if(!(g<n))return A.a(b0,g)
e=b0[g]
a2+=a3*e-f*a4}}a5=a2>0
if(a1<3||Math.abs(a2)*0.5<r){a7.a=j
if(a5)q.$0()
continue}if(a5){i=a7.b
if(i>=0){b2.ce(b0,i,j,b1)
B.c.S(b1)}a7.b=j}else{i=a7.b
if(i>=0)b1.push(j-i)
else a7.a=j}}q.$0()},
f2(){var s,r,q,p,o,n=A.b([],t.Y)
for(s=this.z,r=s.c,q=0;q<r.length-1;){p=s.a
o=r[q]*2;++q
n.push(new Float32Array(A.N(new Float64Array(p.subarray(o,A.aZ(o,r[q]*2,p.length))))))}return n},
eP(a,b,c,d,e){return new A.b7(this.iV(a,b,c,d,e),t.an)},
iV(a,b,c,d,e){var s=this
return function(){var r=a,q=b,p=c,o=d,n=e
var m=0,l=2,k=[],j,i,h,g,f,a0,a1
return function $async$eP(a2,a3,a4){if(a3===1){k.push(a4)
m=l}for(;;)switch(m){case 0:a0=s.z
a1=a0.a
j=a1.length,i=0
case 3:if(!(h=i+1,h<a0.b)){m=5
break}if(!(i<j)){A.a(a1,i)
m=1
break}g=a1[i]
if(!(h<j)){A.a(a1,h)
m=1
break}f=a1[h]
if(g<0||f<0||g>=4096||f>=4096){m=4
break}m=6
return a2.b=new A.bn(r,q,p,g,f,null,o,n,!1,!1),1
case 6:case 4:i+=2
m=3
break
case 5:case 1:return 0
case 2:return a2.c=k.at(-1),3}}}},
ez(a,b,c,d){var s=A.b([],t.e)
A.rI(b.x,c,b.f,b.e,b.r,this.ay,new A.lG(d,b,s,a),b.d,!0)
return s},
iC(a,b,c){return this.ez(a,b,!1,c)},
iB(a,b,c){return this.ez(a,b,c,null)}}
A.lL.prototype={
$2(a,b){var s=this.a
if(b>s)s=this.b||a<s+1
else s=!1
return s},
$S:20}
A.lN.prototype={
$2(a,b){var s,r,q,p,o,n,m,l,k,j=this,i=b.CW,h=i.length
if(h===0){h=j.a
if(!(a>=0&&a<h.length))return A.a(h,a)
s=h[a]
if(s==null){s=new A.aw(a,null,new A.ac(new Float64Array(64)),A.b([],t.lQ))
h[a]=s
j.b.push(s)}return s}r=[]
for(q=j.c,p=0;p<i.length;i.length===h||(0,A.i)(i),++p){o=i[p]
if(B.d.az(o,"$geometry:")){n=$.rq.h(0,o)
n=n==null?null:n.$1(q)}else n=q.b.h(0,o)
r.push(n)}m=""+a+"|"+B.c.aj(r,"\x01")
h=j.d
s=h.h(0,m)
if(s!=null)return s
l=B.c.t(i,"$id")?4096:64
q=j.e
if(!(a>=0&&a<q.length))return A.a(q,a)
n=q[a]
if(n>=l){h=j.f
if(!(a<h.length))return A.a(h,a)
h=h[a]
h.toString
return h}q[a]=n+1
q=A.u(t.N,t.X)
for(k=0;k<i.length;++k){if(!(k<r.length))return A.a(r,k)
n=r[k]
if(n!=null)q.m(0,i[k],n)}s=new A.aw(a,q,new A.ac(new Float64Array(64)),A.b([],t.lQ))
r=j.f
if(!(a<r.length))return A.a(r,a)
r[a]=s
h.m(0,m,s)
j.b.push(s)
return s},
$S:120}
A.lM.prototype={
$0(){var s=this.a
if(s.a)return
s.a=!0
s=this.b.z
s.b=0
B.c.S(s.c)
this.c.aH().bf(s)},
$S:0}
A.lS.prototype={
$0(){var s,r
this.c.$0()
s=this.a
r=s.c
if(r!==1){this.b.jm(r)
s.c=1}},
$S:0}
A.lO.prototype={
$0(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=this
d.c.$0()
s=d.a.c/4096
r=B.a.a8(1,d.d)
q=A.b([],t.b)
for(p=d.b.z,o=p.c,n=d.e,m=d.f,l=t.n,k=0;k<o.length-1;){j=A.b([],l)
if(!(k<o.length))return A.a(o,k)
i=o[k];++k
for(;;){if(!(k<o.length))return A.a(o,k)
if(!(i<o[k]))break
h=p.a
g=i*2
f=h.length
if(!(g<f))return A.a(h,g)
e=h[g];++g
if(!(g<f))return A.a(h,g)
B.c.v(j,A.b([(n+e*s)/r*360-180,A.B9((m+h[g]*s)/r)],l));++i}q.push(j)}return q},
$S:121}
A.lR.prototype={
$2(a9,b0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7=this,a8=null
a7.c.$0()
if(b0.r){s=a7.d
r=a7.b.b.h(0,A.AM(s.b.h(0,"$id")))
s.e=r==null?B.f:r}s=a7.d
r=A.z(b0.a.$1(s))
if(r==null)r=0
q=Math.max(0,r)
r=A.z(b0.b.$1(s))
if(r==null)r=0
p=Math.max(0,r)
o=A.aO(b0.c.$1(s))
if(o==null)o=B.b3
r=a7.b
n=r.Q
B.c.S(n)
m=r.as
B.c.S(m)
for(l=r.z,k=l.c,j=0;j<k.length-1;){n.push(k[j]);++j
if(!(j<k.length))return A.a(k,j)
m.push(k[j])}i=a7.e.aH()
A:{if(i instanceof A.eU){k=a7.a.b===1
h=i}else{h=a8
k=!1}if(k){k=h
break A}k=a8
break A}g=a7.f
f=g.h(0,a9)
if(f==null){r=r.c
f=r.c==null?a8:A.vJ(1,a7.r,a7.w)
e=new Float64Array(4096)
d=new Float64Array(4096)
c=new Float64Array(4096)
b=new Float64Array(4096)
a=new Float64Array(256)
a0=new Float64Array(4096)
a1=new Float64Array(4096)
a2=new Float64Array(4096)
a3=new Float64Array(256)
a4=new Float64Array(4096)
r=new A.fM(a9,r.d,b0.d,f,new A.ac(e),new A.ac(d),new A.ac(c),new A.ac(b),new A.ac(a),new A.ac(a0),new A.ac(a1),new A.ac(a2),a3,new A.ac(a4),new A.ac(new Float64Array(4096)),A.b([],t.t),A.b([],t.s))
g.m(0,a9,r)}else r=f
l=l.a
g=b0.e.$1(s)
g=A.z(g)
if(g==null)g=0
g=A.vJ(g,a7.r,a7.w)
f=k==null
e=f?a8:k.d
if(e==null)e=1
k=f?a8:k.e
f=b0.f
a5=f==null?a8:f.$1(s)
B:{if(typeof a5=="string"){f=a5.length!==0
a6=a5}else{a6=a8
f=!1}if(f){f=a6
break B}f=a8
break B}r.jK(0,l,n,m,q,p,o,e,k,f,g)
s.e=B.f},
$S:122}
A.lJ.prototype={
$1(a){var s,r,q,p,o,n,m,l,k,j,i=this.a,h=new A.lK(i,a)
for(i=i.z,s=i.c,r=this.b,q=0;q<s.length-1;){p=s[q]*2;++q
o=s[q]*2
for(n=p;n<o;n+=2)h.$1(n)
m=r.b
if(m===r)A.Z(A.h1(""))
l=!1
if(m.ga2()===3)if(o-p>=6){m=i.a
l=m.length
if(!(p<l))return A.a(m,p)
k=m[p]
j=o-2
if(!(j>=0&&j<l))return A.a(m,j)
if(k===m[j]){k=p+1
if(!(k<l))return A.a(m,k)
k=m[k]
j=o-1
if(!(j>=0&&j<l))return A.a(m,j)
j=k!==m[j]
m=j}else m=!0}else m=l
else m=l
if(m)h.$1(p)}},
$S:123}
A.lK.prototype={
$1(a){var s,r,q,p=this.a.z.a,o=p.length
if(!(a<o))return A.a(p,a)
s=p[a]
r=a+1
if(!(r<o))return A.a(p,r)
q=p[r]
if(s<0||q<0||s>=4096||q>=4096)return
this.b.c.a9(s,q)},
$S:16}
A.lU.prototype={
$2(c5,c6){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3=this,c4=null
for(s=c3.b,r=s.z,q=r.c,p=c3.e,o=c5.x,n=c3.d,m=n>0,l=c3.c,k=c6.c,j=c6.d,i=c5.Q,h=c3.f,g=c5.ay,f=c5.ax,e=c5.at,d=c5.r,c=c5.ch,b=t.jW,a=c3.a,a0=g==null,a1=f==null,a2=e==null,a3=c==null,a4=0;a4<q.length-1;a4=a6){a5=q[a4]
a6=a4+1
a7=q[a6]
a8=l.b
if(a8===l)A.Z(A.h1(""))
if(a8.ga2()===2){if(i){a8=l.b
if(a8===l)A.Z(A.h1(""))
a8=a8 instanceof A.du}else a8=!1
if(a8){a8=l.b
if(a8===l)A.Z(A.h1(""))
a9=b.a(a8).a}else a9=c4
b0=a9!=null&&a9.length>a4*2+1
b1=r.a
if(m)b1=A.vn(b1,a5,a7,n)
a8=m?0:a5
b2=m?b1.length/2|0:a7
switch(a3?c4:c.$1(h)){case"round":b3=B.an
break
case"square":b3=B.ao
break
case"butt":b3=B.H
break
default:b3=d
break}switch(a2?c4:e.$1(h)){case"round":b4=B.aN
break
case"bevel":b4=B.ap
break
case"miter":b4=B.T
break
default:b4=c4
break}b5=a1?c4:f.$1(h)
if(!(typeof b5=="number"))if(typeof b5=="string")b5=A.a8(b5)
else if(A.V(b5))b5=b5?1:0
else b5=c4
if(b5==null)b5=c4
b6=a0?c4:g.$1(h)
if(!(typeof b6=="number"))if(typeof b6=="string")b6=A.a8(b6)
else if(A.V(b6))b6=b6?1:0
else b6=c4
if(b6==null)b6=c4
if(b0){b7=a4*2
if(!(b7<a9.length))return A.a(a9,b7)
b7=a9[b7]}else b7=i?0:c4
if(b0){b8=a4*2+1
if(!(b8<a9.length))return A.a(a9,b8)
b8=a9[b8]/a.b}else b8=0
c6.cd(b1,a8,b2,p,b3,b4,b5,b6,b7,b8)
continue}b9=a7-a5
if(b9<3)continue
a8=s.at
c0=b9+1
if(a8.length<c0*2)a8=s.at=new Float64Array(c0*4)
b2=b9*2
B.n.a0(a8,0,b2,r.a,a5*2)
a8=s.at
b3=a8.length
if(0>=b3)return A.a(a8,0)
b4=a8[0]
a8.$flags&2&&A.q(a8)
if(!(b2>=0&&b2<b3))return A.a(a8,b2)
a8[b2]=b4;++b2
if(1>=b3)return A.a(a8,1)
b4=a8[1]
if(!(b2<b3))return A.a(a8,b2)
a8[b2]=b4
if(m)c1=A.vn(a8,0,c0,n)
else c1=a8
if(m)c0=c1.length/2|0
if(o){c2=B.a.u(k.b,2)
k.dl(c1,0,c0*2)
j.push(new A.eK(c2,B.a.u(k.b,2)))}else c6.jL(c1,0,c0,p,!0)}},
$S:124}
A.lT.prototype={
$1(a){var s,r,q,p,o=this,n=o.b,m=n.c.ay
if(!(a>=0&&a<m.length))return A.a(m,a)
s=m[a]
r=s.f
A:{if(B.a1===r||B.am===r){m=o.c.aH().ga2()===3
break A}if(B.M===r){m=!0
break A}if(B.F===r){m=o.c
m=s.x?m.aH().ga2()===3:m.aH().ga2()!==1
break A}m=null}if(!m||!s.e.$1(o.d))return
q=s.a
if(q!=null)return o.e.$2(a,q)
p=o.f.$2(a,s)
if(r===B.a1){o.r.$0()
n.hu(p,o.a.c,o.w)
return}o.x.$0()
if(r===B.M)o.y.$1(p)
else o.z.$2(s,p)},
$S:16}
A.lP.prototype={
$1(b9){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4=this,b5=null,b6={},b7=b4.a,b8=b7.c.CW
if(!(b9>=0&&b9<b8.length))return A.a(b8,b9)
s=b8[b9]
r=s.b
q=b4.b
if(!r.d.$1(q))return
b6.a=null
p=A.B8(r.e.$1(q))
o=b6.a=p.a
n=p.b
m=r.f
l=m==null?"":A.af(m.$1(q))
if(A.qu(o).length===0&&!B.d.t(o,A.G(57599))&&l.length===0)return
k=A.r(r.r.$1(q))
j=B.d.az(k,"line")
i=(b8.length-1-b9)*4096
h=A.zM(s,q)
b8=A.z(r.at.$1(q))
g=(b8==null?0:b8)*3.141592653589793/180
b8=r.ax
if(b8.gi(0)===0&&n==null)f=b5
else{m=A.u(t.N,t.X)
for(e=b8.$ti,b8=new A.ad(b8,b8.gi(0),e.j("ad<y.E>")),e=e.j("y.E");b8.k();){d=b8.d
if(d==null)d=e.a(d)
if(B.d.az(d,"$geometry:")){c=$.rq.h(0,d)
c=c==null?b5:c.$1(q)}else c=q.b.h(0,d)
m.m(0,d,c)}if(n!=null)m.m(0,"$format",n)
f=m}b8=b4.c
if(b8.aH().ga2()===3&&!j){b4.d.$0()
for(b7=A.Bu(b7.z),b8=b7.length,r=b4.e,q=i+h,b=0;b<b7.length;b7.length===b8||(0,A.i)(b7),++b){m=b7[b]
a=m.a
a0=m.b
if(a<0||a0<0||a>=4096||a0>=4096)continue
m=new A.bn(b9,q,b6.a,a,a0,b5,l,g,!1,!0)
m.Q=f
r.push(m)}return}if(b8.aH().ga2()===1){if(j)return
b4.d.$0()
for(b7=new A.dz(b7.eP(b9,i+h,b6.a,l,g).a()),b8=b4.e;b7.k();){r=b7.b
r.Q=f
b8.push(r)}return}b4.d.$0()
b8=b4.f
a1=Math.max(0,B.b.am(r.z-b8))
m=k==="line-center"
a2=m?1/0:r.w*8/B.a.a8(1,a1)/b4.r
a3=q.a
q.a=b8+1
b8=s.d
a4=A.vq(b8.$1(q),16)
q.a=18
a5=A.vq(b8.$1(q),a4)
q.a=a3
a6=a5*4096/512/b4.r
if(j&&b6.a.length!==0&&!r.x){b8=A.b([],t.Y)
for(q=b7.z,e=q.c,a7=0;a7<e.length-1;){d=q.a
c=e[a7]*2;++a7
b8.push(new Float32Array(A.N(new Float64Array(d.subarray(c,A.aZ(c,e[a7]*2,d.length))))))}r=r.as==null?50:h
q=b6.a
e=b7.gb6().fV(s,b6.a,n,a4,!0)
d=s.dv
if(d==null)d=0.7853981633974483
a8=new A.cG(0,i+r,q,a2,e*a6,a6,d,f,b8,l)
if(k==="line"&&b8.length!==0){b7=b4.w
b8=b7.h(0,b9)
if(b8==null){b8=A.b([],t.d)
b7.m(0,b9,b8)
b7=b8}else b7=b8
J.fi(b7,a8)}else B.c.v(b4.e,b7.iB(b9,a8,m))
return}if(!j){b7=b7.z
a9=b7.a
for(b7=b7.c,r=r.as==null,b8=b4.e,q=a9.length,a7=0;a7<b7.length-1;++a7){b0=b7[a7]*2
if(!(b0<q))return A.a(a9,b0)
a=a9[b0]
m=b0+1
if(!(m<q))return A.a(a9,m)
a0=a9[m]
if(a<0||a0<0||a>=4096||a0>=4096)continue
m=r?50:h
m=new A.bn(b9,i+m,b6.a,a,a0,b5,l,g,!1,!1)
m.Q=f
b8.push(m)}return}b1=b6.a.length===0&&!r.y
if(l.length===0)b2=0
else{b8=b7.gb6().c.h(0,l)
b8=b8==null?b5:b8.a
if(b8==null)b8=0
q=A.z(s.k4.$1(q))
b2=b8*(q==null?1:q)*a6/24}b8=b6.a.length===0?0:b7.gb6().l2(s,b6.a,n,a4)*a6
b3=Math.max(b8,b2)
if(k==="line"&&b6.a.length!==0){b8=b4.x
q=b8.h(0,b9)
if(q==null){q=A.b([],t.d)
b8.m(0,b9,q)
b8=q}else b8=q
r=r.as==null?50:h
q=b6.a
m=s.dv
if(m==null)m=0.7853981633974483
J.fi(b8,new A.cG(g,i+r,q,a2,b3,a6,m,f,b7.f2(),l))
return}b8=b7.f2()
r=s.dv
if(r==null)r=0.7853981633974483
A.rI(b8,m,a6,b3,r,b7.ay,new A.lQ(b6,b4.e,b9,i,s,h,l,b1,g,f),a2,b6.a.length!==0)},
$S:16}
A.lQ.prototype={
$4(a,b,c,d){var s=this,r=s.e.b.as==null?50:s.f,q=s.a.a,p=s.w,o=s.x
if(p)o=c+o
p=new A.bn(s.c,s.d+r,q,a,b,null,s.r,o,p,!0)
p.Q=s.y
return s.b.push(p)},
$S:34}
A.lH.prototype={
$4(a,b,c,d){var s,r=this,q=r.c
if(A.vH(r.b,q,a,b))return
s=new A.bn(r.a.a,q.b,q.c,a,b,null,q.y,q.a,!1,!0)
s.Q=q.w
r.d.push(s)},
$S:34}
A.lI.prototype={
$2(a,b){return a.a-b.a},
$S:126}
A.lE.prototype={
$1(a){var s,r=this,q=r.b
if(!(a<q.length))return A.a(q,a)
s=q[a].aU(r.c)
q=r.d
if(q!=null&&s.h(0,q)!=null)s.m(0,"$id",s.h(0,q))
q=r.a.y
q.b=s
q=A.z(r.e.$1(q))
return q==null?0:q},
$S:4}
A.lF.prototype={
$2(a,b){var s,r,q=this.a,p=q.length
if(!(a>=0&&a<p))return A.a(q,a)
s=q[a]
if(!(b>=0&&b<p))return A.a(q,b)
r=B.b.a1(s,q[b])
return r!==0?r:B.a.a1(a,b)},
$S:33}
A.lD.prototype={
$0(){var s=this,r=s.a,q=r.b
if(q>=0)s.c.ce(s.d,q,r.a,s.b.ax)
r.b=-1
B.c.S(s.b.ax)},
$S:0}
A.lG.prototype={
$4(a,b,c,d){var s,r=this,q=r.a
if(q!=null&&A.vH(q,r.b,a,b))return
q=r.b
s=new A.bn(r.d,q.b,q.c,a,b,d,q.y,0,!1,!1)
s.Q=q.w
r.c.push(s)},
$S:34}
A.bh.prototype={
gaM(){var s=this.d,r=this.a
return s>r?s:r},
G(a,b){var s=this
if(b==null)return!1
return b instanceof A.bh&&b.a===s.a&&b.b===s.b&&b.c===s.c&&b.gaM()===s.gaM()},
gR(a){var s=this,r=s.a
return(r*4194304+s.b)*4194304+s.c+s.gaM()-r},
p(a){var s=this,r=s.a,q=""+r+"/",p=""+s.b,o=""+s.c
return s.gaM()>r?q+p+"/"+o+"@"+s.gaM():q+p+"/"+o}}
A.aw.prototype={
ce(a,b,c,d){var s,r,q=this.ev(a,b,c)
if(d.length===0)s=B.P
else{r=A.T(d,t.S)
s=r}this.d.push(new A.eM(s,q.a,q.b))},
by(a,b,c,d,e,f,g,h,i,j,k){var s=this.ev(a,b,c)
this.d.push(new A.eE(d,k,e,f,g,j,h,i,s.a,s.b))},
cd(a,b,c,d,e,f,g,h,i,j){return this.by(a,b,c,d,e,!1,f,g,h,i,j)},
jL(a,b,c,d,e){var s=null
return this.by(a,b,c,d,B.H,e,s,s,s,s,0)},
ev(a,b,c){var s=this.c,r=B.a.u(s.b,2)
s.dl(a,b*2,c*2)
return new A.f(r,B.a.u(s.b,2))},
dE(a5,a6,a7,a8){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1=null,a2=this.c.a,a3=A.uq(new A.m_(a5,a7,a8)),a4=A.uq(new A.m0(a5,a6))
for(s=this.d,r=s.length,q=0;q<s.length;s.length===r||(0,A.i)(s),++q){p=s[q]
o=p instanceof A.eM
n=a1
m=a1
if(o){l=p.a
k=p.b
m=p.c
n=k
j=l}else j=a1
if(o){a3.d7().ce(a2,j,n,m)
continue}o=p instanceof A.eK
n=a1
if(o){l=p.a
k=p.b
n=k
j=l}else j=a1
if(o){a4.d7().jM(a2,j,n)
continue}i=p instanceof A.eE
h=i?p:a1
if(i){i=a4.d7()
g=h.a
f=h.b
e=h.c
d=h.e
c=h.f
b=h.r
a=h.w
a0=h.d
i.by(a2,g,f,e,d,c,b,h.x,h.y,a,a0)}}},
jV(a,b,c){var s=new Float64Array(256),r=new Float64Array(256),q=new Float64Array(256),p=new Float64Array(256),o=new Uint32Array(256),n=A.b([],t.bw),m=new A.fx(a.f===B.F,a.w,a.y,new A.ac(s),new A.ac(r),new A.ac(q),new A.ac(p),new A.df(o),n)
this.dE(m,a,b,c)
m.cV()
return n}}
A.m_.prototype={
$0(){return new A.dY(this.a,this.b,this.c)},
$S:127}
A.m0.prototype={
$0(){var s=this.b
return new A.e9(this.a,s.as,s.z,new Float64Array(512))},
$S:128}
A.d0.prototype={}
A.eM.prototype={}
A.eK.prototype={}
A.eE.prototype={}
A.o2.prototype={
$0(){var s,r,q,p=this,o=p.b
if(o==null)o=null
else{s=p.a
r=p.c
q=p.d
q=B.c.v(o,A.b([s.b/r*q-p.e,s.a/r*q-p.f],t.n))
o=q}return o},
$S:0}
A.nW.prototype={
$3(a,b,c){var s,r,q,p,o=this.a,n=a*2,m=this.b,l=n+m,k=o.length
if(!(l<k))return A.a(o,l)
l=o[l]
s=b*2
r=s+m
if(!(r<k))return A.a(o,r)
r=o[r]
q=1-m
n+=q
if(!(n>=0&&n<k))return A.a(o,n)
n=o[n]
s+=q
if(!(s>=0&&s<k))return A.a(o,s)
p=n+(o[s]-n)*((c-l)/(r-l))
o=this.c
if(m===0)o.a9(c,p)
else o.a9(p,c)},
$S:129}
A.ii.prototype={$iby:1,
gar(){return this.a},
gaW(){return this.b},
gaX(){return this.c}}
A.eU.prototype={
aU(a){return this.b},
bf(a){var s,r,q,p,o,n,m,l,k,j=this.a===1
if(j)a.c.push(a.b>>>1)
for(s=this.c,r=s.length,j=!j,q=a.c,p=0;p<s.length;s.length===r||(0,A.i)(s),++p){o=s[p]
if(j)q.push(a.b>>>1)
for(n=o.length,m=0;m<n;m+=2){l=o[m]
k=m+1
if(!(k<n))return A.a(o,k)
a.bz(l,o[k])}}q.push(a.b>>>1)},
$ici:1,
ga2(){return this.a}}
A.m1.prototype={
j3(a,b,c){if(this.x==null)return null
return null},
fG(a,b,c){var s,r=this,q=r.w
if(q!=null){s=r.r
s=s==null?null:!s.geW()
s=s===!0}else s=!0
if(s)return null
return q+"/"+r.c+"/"+a+"/"+b+"/"+c+r.e},
bE(a,b,c,d,e){return this.kR(a,b,c,d,e)},
kR(a,b,c,d,e){var s=0,r=A.O(t.C),q,p=2,o=[],n=this,m,l,k,j,i,h,g,f
var $async$bE=A.P(function(a0,a1){if(a0===1){o.push(a1)
s=p}for(;;)switch(s){case 0:if(!n.b.kl(a,b,c)){q=new Uint8Array(0)
s=1
break}s=!e?3:4
break
case 3:l=n.j3(a,b,c)
m=null
s=l!=null?5:6
break
case 5:m=l
p=8
s=11
return A.B(A.qz(m),$async$bE)
case 11:k=a1
q=k
s=1
break
p=2
s=10
break
case 8:p=7
f=o.pop()
s=10
break
case 7:s=2
break
case 10:case 6:case 4:i=n.fG(a,b,c)
s=12
return A.B(n.ca(a,b,c,d),$async$bE)
case 12:h=a1
if(i!=null&&h!=null&&!B.Q.gC(h)){g=A.ul()
k=A.qS(i,h).aB(new A.m2(n,h),new A.m3(),t.H).bi(new A.m4(n,i,g))
n.Q.m(0,i,k)
if(g.b!==g)A.Z(new A.bu("Local '' has already been initialized."))
g.b=k}q=h
s=1
break
case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$bE,r)},
bB(a,b,c){return this.kh(a,b,c)},
kh(a,b,c){var s=0,r=A.O(t.H),q,p=this,o,n
var $async$bB=A.P(function(d,e){if(d===1)return A.K(e,r)
for(;;)switch(s){case 0:n=p.fG(a,b,c)
if(n==null){s=1
break}o=p.Q.h(0,n)
s=3
return A.B(o instanceof A.A?o:A.rg(o,t.H),$async$bB)
case 3:s=4
return A.B(A.rN(n),$async$bB)
case 4:case 1:return A.L(q,r)}})
return A.M($async$bB,r)},
ca(a,b,c,d){return this.i8(a,b,c,d)},
i8(a,b,c,d){var s=0,r=A.O(t.C),q,p=this,o,n,m,l,k
var $async$ca=A.P(function(e,f){if(e===1)return A.K(f,r)
for(;;)switch(s){case 0:k=p.r
if(k!=null){q=k.aC(a,b,c)
s=1
break}o=p.b.c?B.a.a8(1,a)-1-c:c
s=3
return A.B(A.qf(p.d,p.a,a,b,o,p.f,d),$async$ca)
case 3:n=f
m=n.a
l=n.b
o=l.a
if(o===204){q=new Uint8Array(0)
s=1
break}if(o===404){q=null
s=1
break}q=l.cq(m)
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$ca,r)},
aV(){var s=this.r
if(s!=null)s.f=null}}
A.m2.prototype={
$1(a){var s=this.a.z
return s==null?null:s.$1(this.b.length)},
$S:130}
A.m3.prototype={
$1(a){},
$S:12}
A.m4.prototype={
$0(){var s=this.a.Q,r=this.b
if(s.h(0,r)==this.c.aH())s.U(0,r)},
$S:24}
A.qP.prototype={
$1(a){return this.b.$1(["session",this.a.a,a])},
$S:9}
A.ih.prototype={
ki(a){var s,r=this.c,q=r.h(0,a)
if(q!=null)return q.a
s=new A.A($.E,t.fm)
r.m(0,a,new A.b4(s,t.hg))
this.a.$1([0,"fetch",a])
return s},
la(){return this.d=this.d.cu(new A.nw(),t.H)}}
A.nw.prototype={
$1(a){return A.tp(B.aJ,t.H)},
$S:132}
A.n4.prototype={
hm(a,b,c){var s,r,q=this,p=q.a,o=p.fr
if(o.length!==0)q.c=A.qL(o,c.gfJ())
s=p.fx
if(s!=null){o=q.b==null
r=s}else{r=null
o=!1}if(o){o=t.S
o=new A.jE(c.gfJ(),r,b.c,b.d,new A.n5(),A.b([],t.s),A.u(t.N,o),new A.fT(A.b([],t.ez),t.dg),A.aN(o),A.aN(o))
o.kN(p)
q.d=o}}}
A.n5.prototype={
$2(a,b){},
$S:133}
A.ig.prototype={
hq(a,b,c){var s,r,q=this,p=b.c
if(p!=null){s=q.a
s.b=A.yo(p,q.b,s)}s=q.a.b
s===$&&A.e()
q.f!==$&&A.an()
q.f=s
s=s.c
s=s==null?null:s.cu(new A.nu(q),t.H)
q.r!==$&&A.an()
q.r=s
r=q.gbo()
if(r instanceof A.bJ)q.as=q.c3(r,b.e)
s=b.a
if(s.length!==0)q.fb(s)},
gbo(){var s,r,q=this,p=q.x
if(p===$){s=q.f
s===$&&A.e()
s=s.a.cx
r=q.c
if(!(r>=0&&r<s.length))return A.a(s,r)
p=q.x=s[r]}return p},
gec(){var s=this.z
return s===$?this.z=new A.eh(this.b.a):s},
gbn(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=this,e=f.Q
if(e===$){s=f.f
s===$&&A.e()
r=s.a
q=f.c
p=s.b
o=f.d
s=s.d
n=t.N
m=t.J
l=new Float64Array(4096)
k=t.t
j=A.b([],k)
i=A.b([],k)
h=A.b([],k)
g=new A.lC(B.cO,r,q,p,s,o,A.u(n,m),A.u(n,m),new A.x(B.f,B.f),new A.e_(l,j),i,h,new Float64Array(4096),A.b([],k))
g.hj(r,p,o,s,q)
f.Q!==$&&A.bb()
f.Q=g
e=g}return e},
bl(a){if(!this.w)this.e.$1(a.ao())},
an(a,b){this.aI(b).cu(new A.nv(this),t.H)
return null},
aV(){var s,r=this
r.w=!0
for(s=r.ch,s=new A.bP(s,s.r,s.e);s.k();)s.d.b.ae()
s=r.ay
if(s!=null)s.aV()
if(r.gbo() instanceof A.bJ)r.gec()},
c3(a,b){return this.j_(a,b)},
j_(a,b){var s=0,r=A.O(t.my),q,p=2,o=[],n=this,m,l,k,j,i,h,g,f
var $async$c3=A.P(function(c,d){if(c===1){o.push(d)
s=p}for(;;)switch(s){case 0:g=new A.nq(a)
p=4
if(typeof b!="string"){i=g.$1(b)
q=i
s=1
break}s=7
return A.B(n.gec().cz(b,n.b.d),$async$c3)
case 7:m=d
l=B.p.cm(B.G.cl(m.cq(b)),null)
if(!t.f.b(l)){i=A.bH("Not GeoJSON at "+b,null,null)
throw A.h(i)}k=g.$1(l)
n.bl(B.bl)
q=k
s=1
break
p=2
s=6
break
case 4:p=3
f=o.pop()
j=A.aq(f)
n.bl(new A.dO(j,0))
i=A.tr(null,null,null,null,!1,null)
q=i
s=1
break
s=6
break
case 3:s=2
break
case 6:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$c3,r)},
fb(a){var s,r=this,q=r.gbo()
if(q instanceof A.cj){s=r.ay
s=(s==null?null:s.a)===a}else s=!0
if(s)return
s=r.ay
if(s!=null)s.aV()
s=q.f
if(s==null)s=q.e
if(s==null)s=""
r.ay=A.y7(a,r.b,q.r,new A.nt(r),s)
r.at.S(0)
s=r.ax
if((s.a.a&30)===0)s.jX()},
dh(a,b,c){return this.i9(a,b,c)},
i9(a,b,c){var s=0,r=A.O(t.p),q,p=this,o,n,m,l,k,j
var $async$dh=A.P(function(d,e){if(d===1)return A.K(e,r)
for(;;)switch(s){case 0:k=(a.a*4194304+a.b)*4194304+a.c
j=c?null:p.at.U(0,k)
if(j!=null){p.at.m(0,k,j)
q=j
s=1
break}o=p.ch
n=o.h(0,k)
if(n==null){m=new A.fu(A.b([],t.f7))
l=new A.nj(p,a,m,c,k).$0()
n=new A.ia(l,m,A.aN(t.S))
o.m(0,k,n)
l.aB(new A.nk(),new A.nl(),t.H).bi(new A.nm(p,k,l))}o=b==null?-1:b
n.c.A(0,o)
q=n.a
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$dh,r)},
hG(a){var s,r,q
if(!this.CW.t(0,a))return
this.cx.A(0,a)
for(s=this.ch,s=new A.bP(s,s.r,s.e);s.k();){r=s.d
q=r.c
if(q.U(0,a)&&q.gC(q))r.b.ae()}},
gcP(){var s,r=this.cy
if(r===$){s=this.gbo()
r=s.b
r=this.cy=r==null?s.gfz():r}return r},
aP(a,b){return this.iw(a,b)},
iv(a){return this.aP(a,null)},
iw(a,b){var s=0,r=A.O(t.ad),q,p=this,o,n,m,l,k
var $async$aP=A.P(function(c,d){if(c===1)return A.K(d,r)
for(;;)switch(s){case 0:l=p.as
s=l!=null?3:4
break
case 3:s=5
return A.B(l,$async$aP)
case 5:q=d.aC(a.a,a.b,a.c)
s=1
break
case 4:o=a.a
s=o>p.gcP()?6:7
break
case 6:n=o-p.gcP()
m=new A.bh(p.gcP(),B.a.bM(a.b,n),B.a.bM(a.c,n),0)
k=A
s=8
return A.B(p.aP(m,b),$async$aP)
case 8:q=k.BI(d,m,a)
s=1
break
case 7:q=A.fe(new A.nn(p,a),new A.np(p,b,p.gbo()),new A.no(p,a,b),t.p,t.ad)
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$aP,r)},
aI(a){return this.jd(a)},
jd(c5){var s=0,r=A.O(t.c_),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4
var $async$aI=A.P(function(c6,c7){if(c6===1){o.push(c7)
s=p}for(;;)switch(s){case 0:c0=c5 instanceof A.hC
c1=c0?c5.b:null
if(c0){a1=m.gbn()
c0=A.u(t.X,t.lb)
for(a2=c1.length,a3=0;a3<c1.length;c1.length===a2||(0,A.i)(c1),++a3){a4=c1[a3]
c0.m(0,a4.a,a4.b)}a1.b=c0
q=null
s=1
break}if(c5 instanceof A.fr){m.gbn().r=!1
q=null
s=1
break}c0=c5 instanceof A.hD
a5=c0?c5.b:null
if(c0){m.fb(a5)
q=null
s=1
break}a6=c5 instanceof A.fv
if(a6)a7=c5.a
else a7=null
if(a6){m.hG(a7)
q=null
s=1
break}if(c5 instanceof A.dX){q=null
s=1
break}a8={}
l=null
a8.a=a8.b=null
k=null
a6=c5 instanceof A.d6
c0=null
a2=null
if(a6){l=c5.a
a9=c5.c
a8.b=a9
b0=c5.d
a8.a=b0
k=c5.b
c0=b0
a2=c0
c0=a9}s=a6?3:4
break
case 3:m.cy=a2
a2=m.CW
a2.A(0,l)
p=6
j=0
s=9
return A.B(m.aP(c0,l),$async$aI)
case 9:i=c7
h=0
g=new A.nr(a8,m,i)
c0=m.r
c0===$&&A.e()
s=c0!=null?10:11
break
case 10:s=12
return A.B(c0,$async$aI)
case 12:case 11:s=13
return A.B(m.a.la(),$async$aI)
case 13:if(m.w)throw A.h(B.a2)
c0=m.f
c0===$&&A.e()
f=c0.d
e=J.d4(i)?new A.c7(null,B.aq,B.aS,B.aT):g.$1(k)
if(J.iE(i)&&m.gbn().gb6().d&&f!=null){new A.ns(a8,m,f,g).$0()
a4=e.b
b1=e.d
b2=new A.c7(e.a,a4,B.aS,b1)
b2.f=!0
e=b2}a4=e
if(k===B.ae){b3=m.y
if(b3===$){b4=c0.a.gfp().t(0,m.c)
m.y!==$&&A.bb()
m.y=b4
b3=b4}c0=b3}else c0=!1
a4.e=c0
c0=l
a4=e
q=new A.hp(a4,c0)
n=[1]
s=7
break
n.push(8)
s=7
break
case 6:p=5
c2=o.pop()
c0=A.aq(c2)
if(c0 instanceof A.dK){c0=l
q=new A.er(B.f1,c0)
n=[1]
s=7
break}else{d=c0
c0=l
a4=A.r(d)
b1=!(d instanceof A.a7)&&!(d instanceof A.e1)
q=new A.er(new A.hq(a4,d instanceof A.a7,b1),c0)
n=[1]
s=7
break}n.push(8)
s=7
break
case 5:n=[2]
case 7:p=2
a2.U(0,l)
m.cx.U(0,l)
s=n.pop()
break
case 8:case 4:c=null
c0=c5 instanceof A.fO
if(c0)c=c5
s=c0?14:15
break
case 14:p=17
a1=c.a
s=20
return A.B(m.iv(c.b),$async$aI)
case 20:c0=c7
a2=m.f
a2===$&&A.e()
a4=c.c
b1=c.d
b6=c.e
b7=c.f
b8=c.r
b8=A.Bv(c0,a2.a,m.c,a4,b1,b6,b7,c.w,b8)
q=new A.dW(b8,a1)
s=1
break
p=2
s=19
break
case 17:p=16
c3=o.pop()
a1=c.a
q=new A.dW(B.ck,a1)
s=1
break
s=19
break
case 16:s=2
break
case 19:case 15:b=null
c0=c5 instanceof A.fl
if(c0)b=c5
s=c0?21:22
break
case 21:a=b.c
p=24
c0=m.as
s=27
return A.B(t.fJ.b(c0)?c0:A.rg(c0,t.jV),$async$aI)
case 27:c0=c7
a0=c0==null?null:c0.x
a1=null
switch(b.b.a){case 0:c0=b.a
a2=a0
if(a2==null)a2=null
else{b9=a2.f.h(0,a)
a2=b9==null?null:b9.f+1}a1=new A.dL(a2,c0)
break
case 1:c0=b.a
a2=a0
a1=new A.d8(A.v0(a2==null?null:a2.fs(a)),c0)
break
case 2:c0=b.a
a2=a0
a1=new A.d8(A.v0(a2==null?null:a2.ky(a,b.d,b.e)),c0)
break}a1=a1
q=a1
s=1
break
p=2
s=26
break
case 24:p=23
c4=o.pop()
a1=b.b===B.aH?new A.dL(null,b.a):new A.d8(B.cl,b.a)
q=a1
s=1
break
s=26
break
case 23:s=2
break
case 26:case 22:case 1:return A.L(q,r)
case 2:return A.K(o.at(-1),r)}})
return A.M($async$aI,r)}}
A.nu.prototype={
$1(a){return this.a.gbn().gb6().c=a},
$S:134}
A.nv.prototype={
$1(a){if(a!=null)this.a.bl(a)},
$S:135}
A.nq.prototype={
$1(a){var s=this.a
return A.tr(a,s.f,s.w,s.r,s.x,s.dz(""))},
$S:136}
A.nt.prototype={
$1(a){return this.a.bl(new A.hs(a,0))},
$S:16}
A.nj.prototype={
$0(){var s=0,r=A.O(t.p),q,p=this,o,n,m
var $async$$0=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:m=p.a
s=m.ay==null?3:4
break
case 3:s=5
return A.B(m.ax.a,$async$$0)
case 5:case 4:o=p.b
s=6
return A.B(m.ay.bE(o.a,o.b,o.c,p.c,p.d),$async$$0)
case 6:n=b
if(n==null)n=new Uint8Array(0)
m=m.at
m.m(0,p.e,n)
if(m.a>24)m.U(0,new A.aC(m,A.C(m).j("aC<1>")).gq(0))
q=n
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$$0,r)},
$S:137}
A.nk.prototype={
$1(a){},
$S:138}
A.nl.prototype={
$1(a){},
$S:12}
A.nm.prototype={
$0(){var s=this.a.ch,r=this.b,q=s.h(0,r)
q=q==null?null:q.a
if(q===this.c)s.U(0,r)},
$S:24}
A.np.prototype={
$1(a){var s,r=this.b
if(r!=null&&this.a.cx.t(0,r))throw A.h(B.a2)
if(a.length===0)return B.aU
try{r=this.c
if(r instanceof A.cj&&r.w)r=A.AB(a)
else{r=A.xt(a).a
r=new A.bf(r,A.C(r).j("bf<2>"))}return r}catch(s){r=A.aq(s)
if(r instanceof A.a7)return null
else if(t.b0.b(r))return null
else throw s}},
$S:139}
A.no.prototype={
$1(a){return this.a.dh(this.b,this.c,a)},
$S:140}
A.nn.prototype={
$0(){var s=0,r=A.O(t.H),q=this,p,o,n,m
var $async$$0=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:p=q.a
o=q.b
n=o.a
m=o.b
o=o.c
p.at.U(0,(n*4194304+m)*4194304+o)
p=p.ay
p=p==null?null:p.bB(n,m,o)
s=2
return A.B(p instanceof A.A?p:A.rg(p,t.H),$async$$0)
case 2:return A.L(null,r)}})
return A.M($async$$0,r)},
$S:27}
A.nr.prototype={
$1(a){var s=this.b,r=s.gbn(),q=this.a,p=q.b,o=s.as,n=q.a
o=o==null?Math.max(n,18):n
p=r.jU(this.c,p.a,o,p.gaM(),a,p.b,p.c)
q=q.b
s=s.as==null?1024:16777216
p.kv(q.a,q.b,q.c,s)
return p},
$S:141}
A.ns.prototype={
$0(){var s=0,r=A.O(t.P),q,p=this,o,n,m,l,k,j,i
var $async$$0=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:l=0
k=t.H
j=p.c
i=j.y
j=j.z
n=p.b
case 3:m=l
if(typeof m!=="number"){q=m.cB()
s=1
break}if(!(m<300&&i.a-j.a>0&&!n.w)){s=4
break}s=5
return A.B(A.tp(B.bo,k),$async$$0)
case 5:m=l
if(typeof m!=="number"){q=m.af()
s=1
break}l=m+1
s=3
break
case 4:if(n.w){s=1
break}o=p.d.$1(B.b6)
n.bl(new A.hv(p.a.b,new A.c7(null,B.aq,o.c,B.aT),0))
case 1:return A.L(q,r)}})
return A.M($async$$0,r)},
$S:142}
A.ac.prototype={
A(a,b){var s,r=this,q=r.b
if(q===r.a.length)r.bY(q+1)
q=r.a
s=r.b++
q.$flags&2&&A.q(q)
if(!(s>=0&&s<q.length))return A.a(q,s)
q[s]=b},
a9(a,b){var s,r,q,p=this,o=p.b+2
if(o>p.a.length)p.bY(o)
o=p.a
s=p.b
r=p.b=s+1
o.$flags&2&&A.q(o)
q=o.length
if(!(s>=0&&s<q))return A.a(o,s)
o[s]=a
p.b=r+1
if(!(r>=0&&r<q))return A.a(o,r)
o[r]=b},
ad(a,b,c,d){var s,r,q,p=this,o=p.b+4
if(o>p.a.length)p.bY(o)
o=p.a
s=p.b
r=p.b=s+1
o.$flags&2&&A.q(o)
q=o.length
if(!(s>=0&&s<q))return A.a(o,s)
o[s]=a
s=p.b=r+1
if(!(r>=0&&r<q))return A.a(o,r)
o[r]=b
r=p.b=s+1
if(!(s>=0&&s<q))return A.a(o,s)
o[s]=c
p.b=r+1
if(!(r>=0&&r<q))return A.a(o,r)
o[r]=d},
dl(a,b,c){var s,r,q,p,o,n,m=this,l=c-b,k=m.b+l
if(k>m.a.length)m.bY(k)
k=m.a
s=m.b
if(l>64)B.n.a0(k,s,s+l,a,b)
else{r=s-b
for(s=a.length,q=k.$flags|0,p=b;p<c;++p){o=r+p
if(!(p>=0&&p<s))return A.a(a,p)
n=a[p]
q&2&&A.q(k)
if(!(o>=0&&o<k.length))return A.a(k,o)
k[o]=n}}m.b+=l},
bY(a){var s,r=this.a,q=r.length*2
while(q<a)q*=2
s=new Float64Array(q)
B.n.a_(s,0,this.b,r)
this.a=s},
gi(a){return this.b}}
A.fF.prototype={
gi(a){return this.a.b},
si(a,b){A.Z(A.ay("fixed"))},
h(a,b){var s=this.a.a
if(!(b>=0&&b<s.length))return A.a(s,b)
return s[b]},
m(a,b,c){var s=this.a.a
s.$flags&2&&A.q(s)
if(!(b>=0&&b<s.length))return A.a(s,b)
s[b]=c
return c},
$iv:1,
$ik:1,
$ip:1}
A.df.prototype={
A(a,b){var s=this,r=s.b,q=s.a,p=q.length
if(r===p){p=new Uint32Array(p*2)
B.q.a_(p,0,r,q)
s.a=p
r=p}else r=q
q=s.b++
r.$flags&2&&A.q(r)
if(!(q<r.length))return A.a(r,q)
r[q]=b},
gi(a){return this.b}}
A.hO.prototype={}
A.qG.prototype={
$1(a){var s=A.b([],t.kG),r=a==null?null:A.ry(t.W.a(a),s)
this.a.postMessage(r,s)},
$S:9}
A.qF.prototype={
$1(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f=this,e=null,d="text",c=a.data
if(!(t.mT.b(c)&&(Array.isArray(c)||c instanceof Array))){c=A.vo(a.data)
c.toString
t.f.a(c)
s=c.h(0,"url")
if(s==null)r=c.H("url")
else r=!0
q=e
p=e
o=!1
if(r){n=typeof s=="string"
if(n){q=c.h(0,d)
if(q==null)r=c.H(d)
else r=!0
if(r)r=typeof q=="string"
else r=o
p=s}else r=o}else{r=o
n=!1}if(r){m=A.af(n?q:c.h(0,d))
c=f.a.a
if(c!=null){c=c.CW
l=c.h(0,p)
if(l==null){l=new A.b4(new A.A($.E,t.j2),t.cc)
c.m(0,p,l)}if((l.a.a&30)===0)l.aK(m)}}else f.a.a=A.wp(c,f.b)
return}c=a.data
k=c==null?e:A.ru(t.dM.a(c))
c=f.a
j=c.b
if(j!=null)return j.A(0,k)
i=c.b=A.ub(t.X)
f.c.postMessage(null)
k.toString
h=c.a
g={}
g.a=null
if(h!=null){g.a=h
new A.qE(g,k,i,f.b).$0()
return}c=k.length
if(c===0)c=e
else{if(0>=c)return A.a(k,0)
c=k[0]}switch(c){case"vmap glyphs":c=A.B_()
break
case"vmap shade":c=A.Bw()
break
default:c=A.BW()
break}c.$3(k,f.b,new A.b5(i,A.C(i).j("b5<1>")))},
$S:143}
A.qE.prototype={
$0(){var s=0,r=A.O(t.H),q,p=this,o,n
var $async$$0=A.P(function(a,b){if(a===1)return A.K(b,r)
for(;;)switch(s){case 0:o=p.a
n=p.b
s=3
return A.B(o.a.cf(n),$async$$0)
case 3:if(b){n=p.c
q=new A.b5(n,A.C(n).j("b5<1>")).Y(0,o.a.gjQ())
s=1
break}o=p.c
q=A.dH(n,p.d,new A.b5(o,A.C(o).j("b5<1>")))
s=1
break
case 1:return A.L(q,r)}})
return A.M($async$$0,r)},
$S:27};(function aliases(){var s=J.cc.prototype
s.hg=s.p
s=A.y.prototype
s.dV=s.a0})();(function installTearOffs(){var s=hunkHelpers._static_2,r=hunkHelpers._instance_1i,q=hunkHelpers._static_1,p=hunkHelpers._static_0,o=hunkHelpers._instance_2u,n=hunkHelpers._instance_0u,m=hunkHelpers._instance_1u,l=hunkHelpers.installStaticTearOff,k=hunkHelpers._instance_0i
s(J,"zn","xc",144)
r(A.bp.prototype,"gfv","t",13)
r(A.de.prototype,"gfv","t",13)
q(A,"Aj","yc",29)
q(A,"Ak","yd",29)
q(A,"Al","ye",29)
p(A,"vg","A6",0)
q(A,"Am","zJ",19)
s(A,"Ao","zL",18)
p(A,"An","zK",0)
o(A.A.prototype,"gef","hN",18)
var j
n(j=A.ez.prototype,"geI","c0",0)
n(j,"geJ","c1",0)
n(j=A.ew.prototype,"geI","c0",0)
n(j,"geJ","c1",0)
m(j=A.cp.prototype,"giL","iM",9)
o(j,"giP","iQ",18)
n(j,"giN","iO",0)
q(A,"Aw","z6",50)
q(A,"BR","y4",30)
s(A,"BZ","xn",38)
l(A,"Bw",3,null,["$3"],["ff"],26,0)
q(A,"AK","aE",147)
q(A,"rV","kN",148)
m(A.hc.prototype,"geO","d6",9)
q(A,"BQ","vF",13)
k(A.eN.prototype,"gi","ak",10)
l(A,"B_",3,null,["$3"],["fa"],26,0)
m(j=A.fk.prototype,"ghy","hz",9)
m(j,"gjQ","jR",9)
m(A.bK.prototype,"gij","en",9)
k(A.c0.prototype,"gi","ak",10)
l(A,"BW",3,null,["$3"],["dH"],26,0)
m(A.ih.prototype,"gfJ","ki",131)
q(A,"Bn","BM",11)
q(A,"Bm","BH",11)
q(A,"Bk","vl",11)
q(A,"Bo","BS",11)
q(A,"Bh","Af",11)
q(A,"Bi","Ai",11)
q(A,"Bj","Ap",11)
q(A,"Bl","Bc",11)
q(A,"Bq","rt",7)})();(function inheritance(){var s=hunkHelpers.mixin,r=hunkHelpers.inherit,q=hunkHelpers.inheritMany
r(A.m,null)
q(A.m,[A.r2,J.U,A.el,J.bl,A.k,A.fw,A.I,A.cw,A.a4,A.y,A.l9,A.ad,A.h5,A.hF,A.hn,A.hk,A.fK,A.ds,A.ca,A.dZ,A.hB,A.ly,A.dy,A.db,A.cn,A.bQ,A.m5,A.kK,A.dU,A.eV,A.k7,A.h3,A.bP,A.h2,A.e5,A.i1,A.hJ,A.eo,A.nB,A.mA,A.mY,A.nG,A.bg,A.hU,A.ip,A.nD,A.ev,A.dz,A.au,A.es,A.dv,A.b6,A.A,A.hK,A.cO,A.ij,A.hL,A.ew,A.hN,A.mD,A.eL,A.cp,A.mo,A.hV,A.n3,A.i_,A.i0,A.fz,A.fC,A.n1,A.nJ,A.f2,A.fD,A.bq,A.mE,A.ha,A.en,A.mF,A.a7,A.ao,A.ab,A.il,A.cM,A.bx,A.kJ,A.co,A.qZ,A.hm,A.fJ,A.kv,A.n6,A.nL,A.mC,A.nC,A.mX,A.kL,A.eu,A.bw,A.e1,A.fu,A.dK,A.eh,A.jg,A.ec,A.hi,A.la,A.ak,A.x,A.cT,A.c9,A.bt,A.kq,A.hc,A.bv,A.dP,A.ll,A.dV,A.jf,A.fN,A.mb,A.bm,A.b3,A.iX,A.jR,A.fp,A.cP,A.ra,A.hl,A.lr,A.k3,A.ma,A.lV,A.cl,A.lz,A.cQ,A.fq,A.iT,A.dw,A.n7,A.cS,A.bR,A.k9,A.ji,A.dd,A.mB,A.fR,A.dx,A.jK,A.k6,A.jp,A.dj,A.k4,A.fP,A.iS,A.fY,A.j1,A.jz,A.lc,A.aV,A.eN,A.jE,A.fS,A.bA,A.jG,A.fT,A.ni,A.em,A.lb,A.hj,A.bZ,A.c_,A.i5,A.fk,A.iU,A.ft,A.bn,A.c7,A.j_,A.io,A.bG,A.kV,A.j0,A.jO,A.fM,A.ex,A.bK,A.hR,A.hZ,A.du,A.jt,A.nz,A.iq,A.k1,A.cG,A.hM,A.i4,A.i3,A.i2,A.kD,A.mw,A.kE,A.kC,A.kF,A.ee,A.ed,A.e_,A.c0,A.kR,A.hW,A.eB,A.bY,A.mW,A.ht,A.hG,A.ml,A.aK,A.hq,A.fy,A.hr,A.eb,A.fx,A.dY,A.e9,A.lC,A.bh,A.aw,A.d0,A.ii,A.eU,A.m1,A.ih,A.n4,A.ig,A.ac,A.hO,A.df])
q(J.U,[J.e2,J.e3,J.e6,J.cC,J.cD,J.cB,J.cb])
q(J.e6,[J.cc,J.n,A.dl,A.ef])
q(J.cc,[J.he,J.bz,J.bM])
r(J.fZ,A.el)
r(J.jX,J.n)
q(J.cB,[J.dg,J.e4])
q(A.k,[A.cm,A.v,A.cF,A.aY,A.cR,A.bS,A.bX,A.bL,A.cX,A.hI,A.ik,A.b7,A.ap])
q(A.cm,[A.cu,A.f3])
r(A.eA,A.cu)
r(A.ey,A.f3)
r(A.bE,A.ey)
q(A.I,[A.cv,A.b2,A.eC,A.hX,A.im])
q(A.cw,[A.iZ,A.iV,A.iY,A.lB,A.qh,A.qj,A.ms,A.mr,A.nM,A.jo,A.mP,A.mT,A.li,A.lg,A.lj,A.mV,A.ko,A.n_,A.qv,A.qw,A.q_,A.jy,A.jw,A.jx,A.kz,A.kx,A.qB,A.qC,A.mk,A.oq,A.qJ,A.qH,A.l3,A.l2,A.l0,A.l1,A.l4,A.l5,A.l7,A.oE,A.pY,A.pW,A.pX,A.oy,A.oL,A.oM,A.oN,A.oJ,A.oK,A.o6,A.o7,A.o8,A.o9,A.oa,A.ob,A.oc,A.od,A.oe,A.ql,A.nR,A.oi,A.oj,A.ok,A.ol,A.om,A.on,A.oh,A.oo,A.op,A.nZ,A.o_,A.oC,A.oR,A.pU,A.pV,A.oS,A.oT,A.oU,A.p4,A.pf,A.pq,A.pB,A.pM,A.pQ,A.pR,A.pS,A.oV,A.oW,A.oP,A.oX,A.oY,A.oZ,A.p_,A.p0,A.p1,A.p2,A.p3,A.p5,A.p6,A.p7,A.p8,A.p9,A.pa,A.pb,A.pc,A.pd,A.pe,A.pg,A.ph,A.pi,A.pj,A.pk,A.pl,A.pm,A.pn,A.po,A.pp,A.pr,A.ps,A.pt,A.pu,A.pv,A.pw,A.oO,A.px,A.py,A.pz,A.pA,A.pC,A.pD,A.pE,A.pF,A.pG,A.pH,A.pI,A.pJ,A.pK,A.pL,A.pN,A.pO,A.pP,A.nX,A.nY,A.jk,A.qo,A.qQ,A.ks,A.kr,A.kt,A.ku,A.kQ,A.kM,A.kP,A.kO,A.ln,A.lm,A.mj,A.md,A.mg,A.mf,A.lq,A.q3,A.q8,A.q9,A.qm,A.oH,A.q0,A.q1,A.lW,A.lX,A.lY,A.lA,A.kn,A.kf,A.ke,A.jj,A.jC,A.jD,A.jB,A.jN,A.jL,A.jM,A.lv,A.lw,A.jU,A.jV,A.jW,A.qn,A.qc,A.jI,A.ow,A.ot,A.ou,A.ov,A.ld,A.ng,A.nh,A.na,A.nb,A.nd,A.iP,A.iK,A.iM,A.iN,A.iJ,A.iG,A.iH,A.kX,A.j8,A.j9,A.jb,A.jc,A.ja,A.j5,A.j6,A.mz,A.my,A.qr,A.oG,A.nP,A.nQ,A.nO,A.mx,A.kT,A.lZ,A.mm,A.q7,A.qx,A.oz,A.oA,A.qD,A.qK,A.jh,A.lJ,A.lK,A.lT,A.lP,A.lQ,A.lH,A.lE,A.lG,A.nW,A.m2,A.m3,A.qP,A.nw,A.nu,A.nv,A.nq,A.nt,A.nk,A.nl,A.np,A.no,A.nr,A.qG,A.qF])
q(A.iZ,[A.iW,A.jY,A.qi,A.nN,A.oD,A.jn,A.jl,A.mQ,A.mU,A.nU,A.kp,A.n2,A.j2,A.jv,A.pZ,A.kw,A.kG,A.qI,A.l6,A.of,A.pT,A.q6,A.n8,A.km,A.kj,A.kk,A.kl,A.kg,A.kh,A.ki,A.kd,A.ka,A.kb,A.kc,A.lu,A.lt,A.lx,A.qb,A.qa,A.nT,A.nS,A.og,A.jH,A.nf,A.kW,A.j7,A.jd,A.jq,A.js,A.nA,A.o0,A.kU,A.qy,A.oB,A.lL,A.lN,A.lR,A.lU,A.lI,A.lF,A.n5])
q(A.a4,[A.bu,A.bV,A.h_,A.hA,A.hh,A.hQ,A.dh,A.fm,A.be,A.et,A.hz,A.ch,A.fB])
r(A.dr,A.y)
r(A.bo,A.dr)
q(A.iY,[A.qs,A.mt,A.mu,A.nE,A.jm,A.mG,A.mL,A.mK,A.mI,A.mH,A.mO,A.mN,A.mM,A.mR,A.mS,A.lh,A.lf,A.lk,A.ny,A.nx,A.mv,A.n9,A.nV,A.mq,A.mp,A.or,A.nI,A.nH,A.kA,A.ky,A.kH,A.kI,A.l8,A.oQ,A.lo,A.mi,A.me,A.mc,A.mh,A.l_,A.kZ,A.k5,A.jA,A.qp,A.jF,A.jJ,A.nc,A.ne,A.iQ,A.iL,A.iI,A.iO,A.je,A.jr,A.k2,A.oF,A.kS,A.mn,A.lM,A.lS,A.lO,A.lD,A.m_,A.m0,A.o2,A.m4,A.nj,A.nm,A.nn,A.ns,A.qE])
q(A.v,[A.a0,A.dT,A.aC,A.bf,A.bO,A.cW,A.eF])
q(A.a0,[A.bT,A.aT,A.as,A.hY])
r(A.dR,A.cF)
r(A.dS,A.cR)
r(A.dc,A.bS)
r(A.cy,A.bL)
q(A.dy,[A.i6,A.i7,A.i8])
q(A.i6,[A.f,A.d_])
q(A.i7,[A.Q,A.i9,A.ia,A.eO,A.ib,A.ic])
q(A.i8,[A.aL,A.eP,A.eQ,A.id,A.ie])
q(A.db,[A.ar,A.bI])
q(A.bQ,[A.dM,A.eS])
q(A.dM,[A.bp,A.de])
r(A.ei,A.bV)
q(A.lB,[A.le,A.dJ])
q(A.b2,[A.e7,A.cE])
r(A.dk,A.dl)
q(A.ef,[A.h7,A.dm])
q(A.dm,[A.eG,A.eI])
r(A.eH,A.eG)
r(A.cd,A.eH)
r(A.eJ,A.eI)
r(A.aU,A.eJ)
q(A.cd,[A.cH,A.cI])
q(A.aU,[A.h8,A.cJ,A.h9,A.cK,A.cL,A.eg,A.ce])
r(A.eY,A.hQ)
q(A.dv,[A.b4,A.eX])
r(A.dt,A.ij)
r(A.eW,A.cO)
r(A.b5,A.eW)
r(A.ez,A.ew)
r(A.cU,A.hN)
r(A.eD,A.eC)
r(A.cY,A.eS)
q(A.fz,[A.j4,A.jZ])
r(A.h0,A.dh)
q(A.fC,[A.k0,A.k_,A.m9,A.hE])
r(A.n0,A.n1)
r(A.m8,A.j4)
q(A.be,[A.cf,A.fW])
q(A.mE,[A.ep,A.d5,A.dN,A.eT,A.a6,A.bU,A.d9,A.di,A.e8,A.bi])
q(A.bv,[A.fV,A.hw])
q(A.hw,[A.hb,A.fU,A.fA,A.ho])
q(A.b3,[A.h6,A.cA])
q(A.h6,[A.br,A.bN,A.bF])
q(A.cl,[A.bJ,A.cj])
q(A.k9,[A.kY,A.ls])
q(A.ni,[A.hP,A.hS,A.hT,A.hH])
q(A.jO,[A.fs,A.jQ])
q(A.ml,[A.d6,A.fv,A.fr,A.hD,A.dX,A.hC,A.fO,A.fl])
q(A.aK,[A.hs,A.dO,A.hv,A.hu,A.dW,A.dL,A.d8])
q(A.hu,[A.hp,A.er])
q(A.d0,[A.eM,A.eK,A.eE])
r(A.fF,A.hO)
s(A.dr,A.hB)
s(A.f3,A.y)
s(A.eG,A.y)
s(A.eH,A.dZ)
s(A.eI,A.y)
s(A.eJ,A.dZ)
s(A.dt,A.hL)
s(A.hO,A.y)})()
var v={G:typeof self!="undefined"?self:globalThis,typeUniverse:{eC:new Map(),tR:{},eT:{},tPV:{},sEA:[]},mangledGlobalNames:{d:"int",c:"double",bD:"num",o:"String",w:"bool",ab:"Null",p:"List",m:"Object",X:"Map",a5:"JSObject"},mangledNames:{},types:["~()","m?(x)","w(x)","c(c)","c(d)","w(bR,d)","o(x)","w(d)","w(@)","~(m?)","d()","c(bD)","ab(@)","w(m?)","w(bR)","c(x)","~(d)","c?(x)","~(m,aP)","~(@)","w(c,c)","w(c)","d(d)","d(c)","ab()","~(c,c)","a_<~>(p<m?>,~(m?),cO<m?>)","a_<~>()","~(d,d,d)","~(~())","w(p<c>)","c(c,c,c,c,c,c)","ak?(x)","d(d,d)","~(c,c,c,bs)","w(o)","c(c,c,c)","c()","d(+distance,over,x,y,z(c,d,d,d,d),+distance,over,x,y,z(c,d,d,d,d))","d(x)","@(x)","m?(m?)","@()","bm()","~(m?,m?)","ab(~)","ab(m,aP)","c(d,d)","w(bZ)","@(o)","@(@)","m?(x)(d)","~(o,o)","X<o,m?>(x)","p<m?>(x)","p<c>?(x)","d(m?,d)","w(a5)","cT(x)","p<o>(x)","c(al,d)","p<@>?(x)","bt(x)","d?(x)","+(c,c,c)(c)","~(d,@)","o(c9)","w(c9)","0^(0^)<m?>","p<c>(o)","c(o)","+(c,c)(o)","ak?()","o(o)","d?()","~(c,c,c)","m?(x)?(o)","cQ()","c(d,c)","ab(~())","w(+(c,c))","w(o,o)","w(cz)","d(+(d,d),+(d,d))","m(x)","@(@,o)","+bottom,left,right,top(c,c,c,c)()","m?(x,m?)","dj()","d?(d)","~(c,c,c,c)","p<d>()","+codes,level,levels(p<d>,d,p<d>)(d,d)","c(c,c)","c(c,+(p<c>,c))","X<d,bA?>()","ab(@,aP)","~(o{global:w,manualZwj:w})","d(co,co)","d(+x,y(c,c),+x,y(c,c))","bZ()","d(c_,c_)","a_<o>()","w(cl)","a_<+attribution,maxZoom,template(o?,d?,o)>()","+attribution,maxZoom,template(o?,d?,o)(o)","bw(bw)","w()","~(bG)","d(c,c)","w(d,d)","c(c,d)","~(d,c,c,c,c,c,c,c,c,c)","c(+x,y(c,c),+x,y(c,c),+x,y(c,c))","o(o,bs{end!w})","c(c,c,c,c)","0&(m,aP)","bh()","w(b3)","w(c,c,c,c,c,c,c,c)","aw(d,bm)","p<p<c>>()","~(d,dV)","~(aw)","~(bm,aw)","+(o,o)(ao<o,o>)","d(aw,aw)","dY()","e9()","~(d,d,c)","~(~)","a_<al?>(o)","a_<~>(~)","~(d,p<aV>)","X<o,+(c,c)>(X<o,+(c,c)>)","ab(aK?)","bK(m?)","a_<al>()","ab(al)","k<by>?(al)","a_<al>(w)","c7(bU)","a_<ab>()","~(a5)","d(@,@)","p<m?(x)>()","m?(x)(c(c))","o(m?)","p<c>(m?)","~(d,d,d,w)"],interceptorsByTag:null,leafTags:null,arrayRti:Symbol("$ti"),rttc:{"2;":(a,b)=>c=>c instanceof A.f&&a.b(c.a)&&b.b(c.b),"2;x,y":(a,b)=>c=>c instanceof A.d_&&a.b(c.a)&&b.b(c.b),"3;":(a,b,c)=>d=>d instanceof A.Q&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;attribution,maxZoom,template":(a,b,c)=>d=>d instanceof A.i9&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;bytes,cancel,jobs":(a,b,c)=>d=>d instanceof A.ia&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;codes,level,levels":(a,b,c)=>d=>d instanceof A.eO&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;features,required,script":(a,b,c)=>d=>d instanceof A.ib&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;height,x,y":(a,b,c)=>d=>d instanceof A.ic&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"4;":a=>b=>b instanceof A.aL&&A.ix(a,b.a),"4;bottom,left,right,top":a=>b=>b instanceof A.eP&&A.ix(a,b.a),"5;distance,over,x,y,z":a=>b=>b instanceof A.eQ&&A.ix(a,b.a),"7;blur,halo,italic,phase,sixteenths,size,weight":a=>b=>b instanceof A.id&&A.ix(a,b.a),"8;a,arg1,arg2,b,c,d,flags,glyph":a=>b=>b instanceof A.ie&&A.ix(a,b.a)}}
A.yI(v.typeUniverse,JSON.parse('{"he":"cc","bz":"cc","bM":"cc","C7":"dl","e2":{"U":[],"w":[],"Y":[]},"e3":{"U":[],"ab":[],"Y":[]},"e6":{"U":[],"a5":[]},"cc":{"U":[],"a5":[]},"cC":{"U":[]},"cD":{"U":[]},"n":{"p":["1"],"v":["1"],"U":[],"a5":[],"k":["1"],"aB":["1"]},"fZ":{"el":[]},"jX":{"n":["1"],"p":["1"],"v":["1"],"U":[],"a5":[],"k":["1"],"aB":["1"]},"cB":{"c":[],"bD":[],"U":[]},"dg":{"c":[],"d":[],"bD":[],"U":[],"Y":[]},"e4":{"c":[],"bD":[],"U":[],"Y":[]},"cb":{"o":[],"U":[],"aB":["@"],"Y":[]},"cm":{"k":["2"]},"cu":{"cm":["1","2"],"k":["2"],"k.E":"2"},"eA":{"cu":["1","2"],"cm":["1","2"],"v":["2"],"k":["2"],"k.E":"2"},"ey":{"y":["2"],"p":["2"],"cm":["1","2"],"v":["2"],"k":["2"]},"bE":{"ey":["1","2"],"y":["2"],"p":["2"],"cm":["1","2"],"v":["2"],"k":["2"],"y.E":"2","k.E":"2"},"cv":{"I":["3","4"],"X":["3","4"],"I.V":"4","I.K":"3"},"bu":{"a4":[]},"bo":{"y":["d"],"p":["d"],"v":["d"],"k":["d"],"y.E":"d"},"v":{"k":["1"]},"a0":{"v":["1"],"k":["1"]},"bT":{"a0":["1"],"v":["1"],"k":["1"],"a0.E":"1","k.E":"1"},"cF":{"k":["2"],"k.E":"2"},"dR":{"cF":["1","2"],"v":["2"],"k":["2"],"k.E":"2"},"aT":{"a0":["2"],"v":["2"],"k":["2"],"a0.E":"2","k.E":"2"},"aY":{"k":["1"],"k.E":"1"},"cR":{"k":["1"],"k.E":"1"},"dS":{"cR":["1"],"v":["1"],"k":["1"],"k.E":"1"},"bS":{"k":["1"],"k.E":"1"},"dc":{"bS":["1"],"v":["1"],"k":["1"],"k.E":"1"},"dT":{"v":["1"],"k":["1"],"k.E":"1"},"bX":{"k":["1"],"k.E":"1"},"bL":{"k":["+(d,1)"],"k.E":"+(d,1)"},"cy":{"bL":["1"],"v":["+(d,1)"],"k":["+(d,1)"],"k.E":"+(d,1)"},"dr":{"y":["1"],"p":["1"],"v":["1"],"k":["1"]},"as":{"a0":["1"],"v":["1"],"k":["1"],"a0.E":"1","k.E":"1"},"db":{"X":["1","2"]},"ar":{"db":["1","2"],"X":["1","2"]},"cX":{"k":["1"],"k.E":"1"},"bI":{"db":["1","2"],"X":["1","2"]},"dM":{"bQ":["1"],"cN":["1"],"v":["1"],"k":["1"]},"bp":{"bQ":["1"],"cN":["1"],"v":["1"],"k":["1"]},"de":{"bQ":["1"],"cN":["1"],"v":["1"],"k":["1"]},"ei":{"bV":[],"a4":[]},"h_":{"a4":[]},"hA":{"a4":[]},"eV":{"aP":[]},"hh":{"a4":[]},"b2":{"I":["1","2"],"X":["1","2"],"I.V":"2","I.K":"1"},"aC":{"v":["1"],"k":["1"],"k.E":"1"},"bf":{"v":["1"],"k":["1"],"k.E":"1"},"bO":{"v":["ao<1,2>"],"k":["ao<1,2>"],"k.E":"ao<1,2>"},"e7":{"b2":["1","2"],"I":["1","2"],"X":["1","2"],"I.V":"2","I.K":"1"},"cE":{"b2":["1","2"],"I":["1","2"],"X":["1","2"],"I.V":"2","I.K":"1"},"i1":{"hg":[],"ea":[]},"hI":{"k":["hg"],"k.E":"hg"},"eo":{"ea":[]},"ik":{"k":["ea"],"k.E":"ea"},"dk":{"U":[],"a5":[],"Y":[]},"ce":{"aU":[],"al":[],"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"],"Y":[],"y.E":"d"},"dl":{"U":[],"a5":[],"Y":[]},"ef":{"U":[],"a5":[]},"h7":{"U":[],"a5":[],"Y":[]},"dm":{"aS":["1"],"U":[],"a5":[],"aB":["1"]},"cd":{"y":["c"],"p":["c"],"aS":["c"],"v":["c"],"U":[],"a5":[],"aB":["c"],"k":["c"]},"aU":{"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"]},"cH":{"cd":[],"bs":[],"y":["c"],"p":["c"],"aS":["c"],"v":["c"],"U":[],"a5":[],"aB":["c"],"k":["c"],"Y":[],"y.E":"c"},"cI":{"cd":[],"cz":[],"y":["c"],"p":["c"],"aS":["c"],"v":["c"],"U":[],"a5":[],"aB":["c"],"k":["c"],"Y":[],"y.E":"c"},"h8":{"aU":[],"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"],"Y":[],"y.E":"d"},"cJ":{"aU":[],"fX":[],"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"],"Y":[],"y.E":"d"},"h9":{"aU":[],"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"],"Y":[],"y.E":"d"},"cK":{"aU":[],"m7":[],"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"],"Y":[],"y.E":"d"},"cL":{"aU":[],"hy":[],"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"],"Y":[],"y.E":"d"},"eg":{"aU":[],"y":["d"],"p":["d"],"aS":["d"],"v":["d"],"U":[],"a5":[],"aB":["d"],"k":["d"],"Y":[],"y.E":"d"},"hQ":{"a4":[]},"eY":{"bV":[],"a4":[]},"ev":{"da":["1"]},"b7":{"k":["1"],"k.E":"1"},"au":{"a4":[]},"dv":{"da":["1"]},"b4":{"dv":["1"],"da":["1"]},"eX":{"dv":["1"],"da":["1"]},"A":{"a_":["1"]},"dt":{"ij":["1"]},"b5":{"cO":["1"]},"eW":{"cO":["1"]},"eC":{"I":["1","2"],"X":["1","2"]},"eD":{"eC":["1","2"],"I":["1","2"],"X":["1","2"],"I.V":"2","I.K":"1"},"cW":{"v":["1"],"k":["1"],"k.E":"1"},"cY":{"bQ":["1"],"cN":["1"],"v":["1"],"k":["1"]},"y":{"p":["1"],"v":["1"],"k":["1"]},"I":{"X":["1","2"]},"eF":{"v":["2"],"k":["2"],"k.E":"2"},"bQ":{"cN":["1"],"v":["1"],"k":["1"]},"eS":{"bQ":["1"],"cN":["1"],"v":["1"],"k":["1"]},"hX":{"I":["o","@"],"X":["o","@"],"I.V":"@","I.K":"o"},"hY":{"a0":["o"],"v":["o"],"k":["o"],"a0.E":"o","k.E":"o"},"dh":{"a4":[]},"h0":{"a4":[]},"c":{"bD":[]},"d":{"bD":[]},"p":{"v":["1"],"k":["1"]},"hg":{"ea":[]},"cN":{"v":["1"],"k":["1"]},"fm":{"a4":[]},"bV":{"a4":[]},"be":{"a4":[]},"cf":{"a4":[]},"fW":{"cf":[],"a4":[]},"et":{"a4":[]},"hz":{"a4":[]},"ch":{"a4":[]},"fB":{"a4":[]},"ha":{"a4":[]},"en":{"a4":[]},"il":{"aP":[]},"ap":{"k":["d"],"k.E":"d"},"fV":{"bv":[]},"hw":{"bv":[]},"hb":{"bv":[]},"fU":{"bv":[]},"fA":{"bv":[]},"ho":{"bv":[]},"h6":{"b3":[]},"br":{"b3":[]},"bN":{"b3":[]},"bF":{"b3":[]},"cA":{"b3":[]},"bJ":{"cl":[]},"cj":{"cl":[]},"hZ":{"by":[]},"du":{"ci":[],"tT":[]},"i3":{"by":[]},"i2":{"ci":[]},"ee":{"by":[]},"ed":{"ci":[]},"im":{"I":["o","m?"],"X":["o","m?"],"I.V":"m?","I.K":"o"},"hs":{"aK":[]},"dO":{"aK":[]},"hv":{"aK":[]},"hu":{"aK":[]},"hp":{"aK":[]},"er":{"aK":[]},"dW":{"aK":[]},"dL":{"aK":[]},"d8":{"aK":[]},"eM":{"d0":[]},"eK":{"d0":[]},"eE":{"d0":[]},"ii":{"by":[]},"eU":{"ci":[]},"fF":{"y":["c"],"p":["c"],"v":["c"],"k":["c"],"y.E":"c"},"x9":{"p":["d"],"v":["d"],"k":["d"]},"al":{"p":["d"],"v":["d"],"k":["d"]},"y9":{"p":["d"],"v":["d"],"k":["d"]},"x8":{"p":["d"],"v":["d"],"k":["d"]},"m7":{"p":["d"],"v":["d"],"k":["d"]},"fX":{"p":["d"],"v":["d"],"k":["d"]},"hy":{"p":["d"],"v":["d"],"k":["d"]},"bs":{"p":["c"],"v":["c"],"k":["c"]},"cz":{"p":["c"],"v":["c"],"k":["c"]}}'))
A.yH(v.typeUniverse,JSON.parse('{"hF":1,"hk":1,"fK":1,"ca":1,"dZ":1,"hB":1,"dr":1,"f3":2,"dM":1,"h3":1,"bP":1,"dm":1,"dz":1,"hL":1,"ez":1,"ew":1,"eW":1,"hN":1,"cU":1,"eL":1,"cp":1,"eS":1,"fz":2,"fC":2}'))
var u={c:"Error handler must accept one Object or one Object and a StackTrace as arguments, and return a value of the returned future's type",a:"The number of bytes to view must be a multiple of 4"}
var t=(function rtii(){var s=A.aF
return{oQ:s("a6"),mm:s("d6"),el:s("bG"),gS:s("bo"),jR:s("da<o>"),j0:s("da<al?>"),p1:s("ar<o,o>"),M:s("bp<o>"),O:s("v<@>"),R:s("a4"),lc:s("fM"),pk:s("bs"),Z:s("cz"),oX:s("dd"),gY:s("C3"),fJ:s("a_<bK?>"),p8:s("a_<~>"),E:s("bI<d,d>"),my:s("bK"),dg:s("fT<aV>"),bW:s("fX"),mT:s("U"),ad:s("k<by>"),e7:s("k<@>"),jQ:s("n<fp>"),_:s("n<a6>"),lW:s("n<fq>"),o_:s("n<bm>"),dY:s("n<fs>"),e:s("n<bn>"),hD:s("n<ft>"),i9:s("n<fy>"),r:s("n<bG>"),nu:s("n<fN>"),Y:s("n<bs>"),w:s("n<cz>"),cY:s("n<dd>"),d1:s("n<fP>"),eJ:s("n<c9>"),kG:s("n<a5>"),ot:s("n<p<p<c>>>"),bo:s("n<p<m>>"),eH:s("n<p<+(c,c)>>"),jn:s("n<p<c_>>"),b:s("n<p<c>>"),fC:s("n<p<d>>"),D:s("n<p<m?>>"),bw:s("n<eb>"),ef:s("n<ed>"),d:s("n<cG>"),aA:s("n<ce>"),G:s("n<m>"),o9:s("n<b3>"),x:s("n<aV>"),kv:s("n<bv>"),cb:s("n<+(p<c>,c)>"),mH:s("n<+(o,p<m?>)>"),m_:s("n<+(o,o)>"),cd:s("n<+(o,w)>"),bU:s("n<+(c,cz)>"),I:s("n<+(c,c)>"),h:s("n<+x,y(c,c)>"),n_:s("n<+(d,cP)>"),eu:s("n<+(d,bA)>"),gd:s("n<+(d,w)>"),A:s("n<+(d,d)>"),cm:s("n<+(d,X<o,m?>?)>"),kb:s("n<+(m?,X<o,m?>)>"),lN:s("n<+(m?,m?)>"),jE:s("n<+(p<ci>,p<d>,p<d>)>"),o:s("n<+codes,level,levels(p<d>,d,p<d>)>"),eL:s("n<+(c,c,c)>"),ny:s("n<+(d,d,df)>"),oZ:s("n<+(d,d,c)>"),Q:s("n<+(d,d,d)>"),hc:s("n<+(m?(x),X<o,m?(x)>,w)>"),a3:s("n<+(c,c,c,c)>"),f9:s("n<+distance,over,x,y,z(c,d,d,d,d)>"),o5:s("n<+a,arg1,arg2,b,c,d,flags,glyph(c,d,d,c,c,c,d,d)>"),m1:s("n<em>"),c:s("n<bR>"),s:s("n<o>"),in:s("n<cP>"),j8:s("n<cQ>"),q:s("n<ci>"),aq:s("n<hr>"),U:s("n<by>"),l:s("n<aw>"),bs:s("n<al>"),jA:s("n<cl>"),ji:s("n<bY>"),c8:s("n<hM>"),fB:s("n<dw>"),a8:s("n<eB>"),ha:s("n<bZ>"),hu:s("n<hR>"),eB:s("n<co>"),cF:s("n<c_>"),lQ:s("n<d0>"),dG:s("n<io>"),u:s("n<w>"),n:s("n<c>"),d2:s("n<@>"),t:s("n<d>"),ez:s("n<p<p<aV?>?>?>"),dM:s("n<m?>"),k9:s("n<+(cG,p<bs>)?>"),e5:s("n<al?>"),nn:s("n<c?>"),g2:s("n<bD>"),V:s("n<m?(x)>"),f7:s("n<~()>"),iy:s("aB<@>"),T:s("e3"),m:s("a5"),et:s("bM"),dX:s("aS<@>"),ht:s("e7<aw,iq>"),kp:s("p<bG>"),iu:s("p<bs>"),aB:s("p<cG>"),nE:s("p<+(c,c)>"),n7:s("p<aw>"),je:s("p<eB>"),B:s("p<c>"),j:s("p<@>"),J:s("p<d>"),W:s("p<m?>"),e1:s("dj"),f:s("X<@,@>"),ju:s("X<d,aV>"),eb:s("X<o,+(c,c)>"),lb:s("X<o,m?>"),dL:s("X<d,bA?>"),F:s("X<m?,m?>"),gQ:s("aT<o,o>"),jW:s("tT"),dl:s("ee"),a:s("dk"),bi:s("cH"),g_:s("cI"),jS:s("cJ"),dQ:s("cd"),aj:s("aU"),nZ:s("cK"),dW:s("cL"),ho:s("ce"),P:s("ab"),K:s("m"),kY:s("b3"),jv:s("aV"),b0:s("cf"),lZ:s("C8"),aK:s("+()"),hT:s("+(p<c>,c)"),l_:s("+(o,bw)"),aL:s("+(c,c)"),aM:s("+x,y(c,c)"),fY:s("+(d,bA)"),lG:s("+(d,w)"),gn:s("+(d,d)"),k:s("+(m?,m?)"),cP:s("+bytes,cancel,jobs(a_<al>,fu,cN<d>)"),mJ:s("+attribution,maxZoom,template(o?,d?,o)"),kT:s("+blur,halo,italic,phase,sixteenths,size,weight(d,d,w,d,d,d,d)"),aI:s("+a,arg1,arg2,b,c,d,flags,glyph(c,d,d,c,c,c,d,d)"),lu:s("hg"),mk:s("bw"),hl:s("as<d>"),cq:s("ak"),L:s("ap"),gp:s("hj"),gl:s("aP"),N:s("o"),dK:s("cQ"),p3:s("bh"),dr:s("aw"),lD:s("cj"),aJ:s("Y"),do:s("bV"),hM:s("m7"),mC:s("hy"),p:s("al"),cx:s("bz"),no:s("aY<o>"),cc:s("b4<o>"),hg:s("b4<al?>"),ou:s("b4<~>"),j2:s("A<o>"),g5:s("A<w>"),j_:s("A<@>"),hy:s("A<d>"),fm:s("A<al?>"),cU:s("A<~>"),iM:s("hW"),mp:s("eD<m?,m?>"),of:s("i5"),ie:s("ig"),an:s("b7<bn>"),m0:s("b7<+(c,c)>"),og:s("b7<+(c,c,c,c)>"),y:s("w"),i:s("c"),z:s("@"),mq:s("@(m)"),ng:s("@(m,aP)"),S:s("d"),gK:s("a_<ab>?"),jV:s("bK?"),hY:s("fR?"),ba:s("fX?"),mU:s("a5?"),g:s("p<@>?"),kR:s("p<m?>?"),X:s("m?"),v:s("m?(x)"),oc:s("bw?"),bl:s("o?"),nF:s("aw?"),lf:s("hy?"),C:s("al?"),c_:s("aK?"),bA:s("bA?"),fU:s("w?"),jX:s("c?"),aV:s("d?"),jh:s("bD?"),cZ:s("bD"),H:s("~"),i6:s("~(m)"),b9:s("~(m,aP)")}})();(function constants(){var s=hunkHelpers.makeConstList
B.bL=J.U.prototype
B.c=J.n.prototype
B.a5=J.e2.prototype
B.a=J.dg.prototype
B.b=J.cB.prototype
B.d=J.cb.prototype
B.bM=J.bM.prototype
B.bN=J.e6.prototype
B.Z=A.cH.prototype
B.n=A.cI.prototype
B.B=A.cJ.prototype
B.at=A.cK.prototype
B.q=A.cL.prototype
B.Q=A.ce.prototype
B.b0=J.he.prototype
B.ax=J.bz.prototype
B.h=new A.a6(0,"l")
B.i=new A.a6(1,"r")
B.C=new A.a6(10,"b")
B.R=new A.a6(11,"s")
B.S=new A.a6(12,"ws")
B.K=new A.a6(13,"on")
B.x=new A.a6(14,"lre")
B.y=new A.a6(15,"lro")
B.r=new A.a6(16,"rle")
B.t=new A.a6(17,"rlo")
B.z=new A.a6(18,"pdf")
B.o=new A.a6(19,"lri")
B.E=new A.a6(2,"al")
B.k=new A.a6(20,"rli")
B.l=new A.a6(21,"fsi")
B.u=new A.a6(22,"pdi")
B.m=new A.a6(3,"en")
B.aj=new A.a6(4,"es")
B.a0=new A.a6(5,"et")
B.L=new A.a6(6,"an")
B.ak=new A.a6(7,"cs")
B.al=new A.a6(8,"nsm")
B.A=new A.a6(9,"bn")
B.a1=new A.d5(0,"fill")
B.F=new A.d5(1,"line")
B.M=new A.d5(2,"circle")
B.am=new A.d5(3,"extrusion")
B.b7=new A.fr(0)
B.a2=new A.dK()
B.b8=new A.fK()
B.aD=function getTagFallback(o) {
  var s = Object.prototype.toString.call(o);
  return s.substring(8, s.length - 1);
}
B.b9=function() {
  var toStringFunction = Object.prototype.toString;
  function getTag(o) {
    var s = toStringFunction.call(o);
    return s.substring(8, s.length - 1);
  }
  function getUnknownTag(object, tag) {
    if (/^HTML[A-Z].*Element$/.test(tag)) {
      var name = toStringFunction.call(object);
      if (name == "[object Object]") return null;
      return "HTMLElement";
    }
  }
  function getUnknownTagGenericBrowser(object, tag) {
    if (object instanceof HTMLElement) return "HTMLElement";
    return getUnknownTag(object, tag);
  }
  function prototypeForTag(tag) {
    if (typeof window == "undefined") return null;
    if (typeof window[tag] == "undefined") return null;
    var constructor = window[tag];
    if (typeof constructor != "function") return null;
    return constructor.prototype;
  }
  function discriminator(tag) { return null; }
  var isBrowser = typeof HTMLElement == "function";
  return {
    getTag: getTag,
    getUnknownTag: isBrowser ? getUnknownTagGenericBrowser : getUnknownTag,
    prototypeForTag: prototypeForTag,
    discriminator: discriminator };
}
B.be=function(getTagFallback) {
  return function(hooks) {
    if (typeof navigator != "object") return hooks;
    var userAgent = navigator.userAgent;
    if (typeof userAgent != "string") return hooks;
    if (userAgent.indexOf("DumpRenderTree") >= 0) return hooks;
    if (userAgent.indexOf("Chrome") >= 0) {
      function confirm(p) {
        return typeof window == "object" && window[p] && window[p].name == p;
      }
      if (confirm("Window") && confirm("HTMLElement")) return hooks;
    }
    hooks.getTag = getTagFallback;
  };
}
B.ba=function(hooks) {
  if (typeof dartExperimentalFixupGetTag != "function") return hooks;
  hooks.getTag = dartExperimentalFixupGetTag(hooks.getTag);
}
B.bd=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Firefox") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "GeoGeolocation": "Geolocation",
    "Location": "!Location",
    "WorkerMessageEvent": "MessageEvent",
    "XMLDocument": "!Document"};
  function getTagFirefox(o) {
    var tag = getTag(o);
    return quickMap[tag] || tag;
  }
  hooks.getTag = getTagFirefox;
}
B.bc=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Trident/") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "HTMLDDElement": "HTMLElement",
    "HTMLDTElement": "HTMLElement",
    "HTMLPhraseElement": "HTMLElement",
    "Position": "Geoposition"
  };
  function getTagIE(o) {
    var tag = getTag(o);
    var newTag = quickMap[tag];
    if (newTag) return newTag;
    if (tag == "Object") {
      if (window.DataView && (o instanceof window.DataView)) return "DataView";
    }
    return tag;
  }
  function prototypeForTagIE(tag) {
    var constructor = window[tag];
    if (constructor == null) return null;
    return constructor.prototype;
  }
  hooks.getTag = getTagIE;
  hooks.prototypeForTag = prototypeForTagIE;
}
B.bb=function(hooks) {
  var getTag = hooks.getTag;
  var prototypeForTag = hooks.prototypeForTag;
  function getTagFixed(o) {
    var tag = getTag(o);
    if (tag == "Document") {
      if (!!o.xmlVersion) return "!Document";
      return "!HTMLDocument";
    }
    return tag;
  }
  function prototypeForTagFixed(tag) {
    if (tag == "Document") return null;
    return prototypeForTag(tag);
  }
  hooks.getTag = getTagFixed;
  hooks.prototypeForTag = prototypeForTagFixed;
}
B.aE=function(hooks) { return hooks; }

B.p=new A.jZ()
B.aF=new A.m()
B.bf=new A.ha()
B.e=new A.l9()
B.G=new A.m8()
B.bg=new A.m9()
B.j=new A.mo()
B.aG=new A.mD()
B.a3=new A.il()
B.aH=new A.d9(0,"zoom")
B.aI=new A.dN(0,"butt")
B.bj=new A.dN(1,"round")
B.bk=new A.dN(2,"square")
B.bl=new A.dO(null,0)
B.bm=new A.dP(6553.6,25.6,0.1,1e4)
B.bn=new A.dP(256,1,0.00390625,32768)
B.aJ=new A.bq(0)
B.bo=new A.bq(1e4)
B.bp=new A.bq(1e7)
B.aK=new A.bq(2e7)
B.bq=new A.bq(3e7)
B.aL=new A.bq(5e4)
B.br=new A.bq(6e7)
B.bs=new A.a7("Font data ends early",null,null)
B.bt=new A.a7("An MLT stream is larger than its tile",null,null)
B.bu=new A.a7("Not a PMTiles version 3 archive",null,null)
B.bv=new A.a7("An MLT map nests past its end",null,null)
B.bw=new A.a7("A string runs past its tile",null,null)
B.bx=new A.a7("An MLT geometry has too many parts",null,null)
B.by=new A.a7("A FastPFOR stream is misaligned",null,null)
B.bz=new A.a7("An MLT geometry has too many rings",null,null)
B.bA=new A.a7("An MLT tile reads past its end",null,null)
B.bB=new A.a7("A FastPFOR exception is missing",null,null)
B.bC=new A.a7("An MLT map key is not a string",null,null)
B.bD=new A.a7("An MLT map value is out of its dictionary",null,null)
B.bE=new A.a7("The PMTiles directory is corrupt",null,null)
B.bF=new A.a7("An MLT map value is cut off",null,null)
B.bG=new A.a7("Not a TrueType font",null,null)
B.a4=new A.a7("A varint runs over ten bytes",null,null)
B.bH=new A.a7("The PMTiles archive is packed with brotli or zstd; only gzip is read",null,null)
B.bI=new A.a7("An MLT block runs past its tile",null,null)
B.bJ=new A.a7("The tile cannot be read",null,null)
B.bK=new A.a7("An MLT map runs past its values",null,null)
B.aM=new A.a7("A length runs past its message",null,null)
B.bO=new A.k_(null)
B.bP=new A.k0(null)
B.H=new A.e8(0,"butt")
B.an=new A.e8(1,"round")
B.ao=new A.e8(2,"square")
B.aN=new A.di(0,"round")
B.ap=new A.di(1,"bevel")
B.T=new A.di(2,"miter")
B.bQ=new A.di(3,"none")
B.bR=s([1536,1541,8,1544,1544,8,1547,1547,8,1568,1568,2,1569,1569,8,1570,1573,3,1574,1574,2,1575,1575,3,1576,1576,2,1577,1577,3,1578,1582,2,1583,1586,3,1587,1599,2,1600,1600,5,1601,1607,2,1608,1608,3,1609,1610,2,1646,1647,2,1649,1651,3,1652,1652,8,1653,1655,3,1656,1671,2,1672,1689,3,1690,1727,2,1728,1728,3,1729,1730,2,1731,1739,3,1740,1740,2,1741,1741,3,1742,1742,2,1743,1743,3,1744,1745,2,1746,1747,3,1749,1749,3,1757,1757,8,1774,1775,3,1786,1788,2,1791,1791,2,1807,1807,1,1808,1808,6,1810,1812,2,1813,1814,7,1815,1817,3,1818,1821,2,1822,1822,3,1823,1831,2,1832,1832,3,1833,1833,2,1834,1834,7,1835,1835,2,1836,1836,3,1837,1838,2,1839,1839,7,1869,1869,3,1870,1880,2,1881,1883,3,1884,1898,2,1899,1900,3,1901,1904,2,1905,1905,3,1906,1906,2,1907,1908,3,1909,1911,2,1912,1913,3,1914,1919,2,1994,2026,2,2042,2042,5,2112,2112,3,2113,2117,2,2118,2119,3,2120,2120,2,2121,2121,3,2122,2131,2,2132,2132,3,2133,2133,2,2134,2136,3,2144,2144,2,2145,2145,8,2146,2149,2,2150,2150,8,2151,2151,3,2152,2152,2,2153,2154,3,2160,2178,3,2179,2181,5,2182,2182,2,2183,2184,8,2185,2189,2,2190,2190,3,2191,2191,2,2192,2193,8,2208,2217,2,2218,2220,3,2221,2221,8,2222,2222,3,2223,2224,2,2225,2226,3,2227,2232,2,2233,2233,3,2234,2248,2,2274,2274,8,6150,6150,8,6151,6151,2,6154,6154,5,6158,6158,8,6176,6264,2,6272,6276,8,6277,6278,1,6279,6312,2,6314,6314,2,8204,8204,8,8205,8205,5,8239,8239,8,8294,8297,8,43072,43121,2,43122,43122,4,43123,43123,8,68288,68292,2,68293,68293,3,68294,68294,8,68295,68295,3,68296,68296,8,68297,68298,3,68299,68300,8,68301,68301,4,68302,68306,3,68307,68310,2,68311,68311,4,68312,68316,2,68317,68317,3,68318,68320,2,68321,68321,3,68322,68323,8,68324,68324,3,68331,68334,2,68335,68335,3,68480,68480,2,68481,68481,3,68482,68482,2,68483,68485,3,68486,68488,2,68489,68489,3,68490,68491,2,68492,68492,3,68493,68493,2,68494,68495,3,68496,68496,2,68497,68497,3,68521,68524,3,68525,68526,2,68527,68527,8,68864,68864,4,68865,68897,2,68898,68898,3,68899,68899,2,69314,69314,3,69315,69316,2,69318,69319,2,69424,69426,2,69427,69427,3,69428,69444,2,69445,69445,8,69457,69459,2,69460,69460,3,69488,69491,2,69492,69493,3,69494,69505,2,69552,69552,2,69553,69553,8,69554,69555,2,69556,69558,3,69559,69559,8,69560,69560,2,69561,69562,3,69563,69564,2,69565,69565,3,69566,69567,2,69568,69568,8,69569,69569,2,69570,69571,3,69572,69572,2,69573,69576,8,69577,69577,3,69578,69578,2,69579,69579,4,69821,69821,8,69837,69837,8,125184,125251,2,125259,125259,1],t.t)
B.bS=s([0,0,0],t.n)
B.bT=s([0,4096],t.n)
B.bU=s([0,4,6,12],t.t)
B.bV=s([0,-1,1],t.n)
B.a6=s([32,32,4,160,160,4,173,173,5,768,879,1,1155,1159,1,1160,1161,3,1425,1469,1,1471,1471,1,1473,1474,1,1476,1477,1,1479,1479,1,1536,1541,5,1552,1562,1,1564,1564,5,1611,1631,1,1648,1648,1,1750,1756,1,1757,1757,5,1759,1764,1,1767,1768,1,1770,1773,1,1807,1807,5,1809,1809,1,1840,1866,1,1958,1968,1,2027,2035,1,2045,2045,1,2070,2073,1,2075,2083,1,2085,2087,1,2089,2093,1,2137,2139,1,2192,2193,5,2199,2207,1,2250,2273,1,2274,2274,5,2275,2306,1,2307,2307,2,2362,2362,1,2363,2363,2,2364,2364,1,2366,2368,2,2369,2376,1,2377,2380,2,2381,2381,1,2382,2383,2,2385,2391,1,2402,2403,1,2433,2433,1,2434,2435,2,2492,2492,1,2494,2496,2,2497,2500,1,2503,2504,2,2507,2508,2,2509,2509,1,2519,2519,2,2530,2531,1,2558,2558,1,2561,2562,1,2563,2563,2,2620,2620,1,2622,2624,2,2625,2626,1,2631,2632,1,2635,2637,1,2641,2641,1,2672,2673,1,2677,2677,1,2689,2690,1,2691,2691,2,2748,2748,1,2750,2752,2,2753,2757,1,2759,2760,1,2761,2761,2,2763,2764,2,2765,2765,1,2786,2787,1,2810,2815,1,2817,2817,1,2818,2819,2,2876,2876,1,2878,2878,2,2879,2879,1,2880,2880,2,2881,2884,1,2887,2888,2,2891,2892,2,2893,2893,1,2901,2902,1,2903,2903,2,2914,2915,1,2946,2946,1,3006,3007,2,3008,3008,1,3009,3010,2,3014,3016,2,3018,3020,2,3021,3021,1,3031,3031,2,3072,3072,1,3073,3075,2,3076,3076,1,3132,3132,1,3134,3136,1,3137,3140,2,3142,3144,1,3146,3149,1,3157,3158,1,3170,3171,1,3201,3201,1,3202,3203,2,3260,3260,1,3262,3262,2,3263,3263,1,3264,3268,2,3270,3270,1,3271,3272,2,3274,3275,2,3276,3277,1,3285,3286,2,3298,3299,1,3315,3315,2,3328,3329,1,3330,3331,2,3387,3388,1,3390,3392,2,3393,3396,1,3398,3400,2,3402,3404,2,3405,3405,1,3415,3415,2,3426,3427,1,3457,3457,1,3458,3459,2,3530,3530,1,3535,3537,2,3538,3540,1,3542,3542,1,3544,3551,2,3570,3571,2,3633,3633,1,3636,3642,1,3655,3662,1,3761,3761,1,3764,3772,1,3784,3790,1,3864,3865,1,3893,3893,1,3895,3895,1,3897,3897,1,3902,3903,2,3953,3966,1,3967,3967,2,3968,3972,1,3974,3975,1,3981,3991,1,3993,4028,1,4038,4038,1,4139,4140,2,4141,4144,1,4145,4145,2,4146,4151,1,4152,4152,2,4153,4154,1,4155,4156,2,4157,4158,1,4182,4183,2,4184,4185,1,4190,4192,1,4194,4196,2,4199,4205,2,4209,4212,1,4226,4226,1,4227,4228,2,4229,4230,1,4231,4236,2,4237,4237,1,4239,4239,2,4250,4252,2,4253,4253,1,4957,4959,1,5760,5760,4,5906,5908,1,5909,5909,2,5938,5939,1,5940,5940,2,5970,5971,1,6002,6003,1,6068,6069,1,6070,6070,2,6071,6077,1,6078,6085,2,6086,6086,1,6087,6088,2,6089,6099,1,6109,6109,1,6155,6157,1,6158,6158,5,6159,6159,1,6277,6278,1,6313,6313,1,6432,6434,1,6435,6438,2,6439,6440,1,6441,6443,2,6448,6449,2,6450,6450,1,6451,6456,2,6457,6459,1,6679,6680,1,6681,6682,2,6683,6683,1,6741,6741,2,6742,6742,1,6743,6743,2,6744,6750,1,6752,6752,1,6753,6753,2,6754,6754,1,6755,6756,2,6757,6764,1,6765,6770,2,6771,6780,1,6783,6783,1,6832,6845,1,6846,6846,3,6847,6877,1,6880,6891,1,6912,6915,1,6916,6916,2,6964,6964,1,6965,6965,2,6966,6970,1,6971,6971,2,6972,6972,1,6973,6977,2,6978,6978,1,6979,6980,2,7019,7027,1,7040,7041,1,7042,7042,2,7073,7073,2,7074,7077,1,7078,7079,2,7080,7081,1,7082,7082,2,7083,7085,1,7142,7142,1,7143,7143,2,7144,7145,1,7146,7148,2,7149,7149,1,7150,7150,2,7151,7153,1,7154,7155,2,7204,7211,2,7212,7219,1,7220,7221,2,7222,7223,1,7376,7378,1,7380,7392,1,7393,7393,2,7394,7400,1,7405,7405,1,7412,7412,1,7415,7415,2,7416,7417,1,7616,7679,1,8192,8202,4,8203,8207,5,8234,8238,5,8239,8239,4,8287,8287,4,8288,8292,5,8294,8303,5,8400,8412,1,8413,8416,3,8417,8417,1,8418,8420,3,8421,8432,1,11503,11505,1,11647,11647,1,11744,11775,1,12288,12288,4,12330,12333,1,12334,12335,2,12441,12442,1,42607,42607,1,42608,42610,3,42612,42621,1,42654,42655,1,42736,42737,1,43010,43010,1,43014,43014,1,43019,43019,1,43043,43044,2,43045,43046,1,43047,43047,2,43052,43052,1,43136,43137,2,43188,43203,2,43204,43205,1,43232,43249,1,43263,43263,1,43302,43309,1,43335,43345,1,43346,43347,2,43392,43394,1,43395,43395,2,43443,43443,1,43444,43445,2,43446,43449,1,43450,43451,2,43452,43453,1,43454,43456,2,43493,43493,1,43561,43566,1,43567,43568,2,43569,43570,1,43571,43572,2,43573,43574,1,43587,43587,1,43596,43596,1,43597,43597,2,43643,43643,2,43644,43644,1,43645,43645,2,43696,43696,1,43698,43700,1,43703,43704,1,43710,43711,1,43713,43713,1,43755,43755,2,43756,43757,1,43758,43759,2,43765,43765,2,43766,43766,1,44003,44004,2,44005,44005,1,44006,44007,2,44008,44008,1,44009,44010,2,44012,44012,2,44013,44013,1,64286,64286,1,65024,65039,1,65056,65071,1,65279,65279,5,65529,65531,5,66045,66045,1,66272,66272,1,66422,66426,1,68097,68099,1,68101,68102,1,68108,68111,1,68152,68154,1,68159,68159,1,68325,68326,1,68900,68903,1,68969,68973,1,69291,69292,1,69370,69375,1,69446,69456,1,69506,69509,1,69632,69632,2,69633,69633,1,69634,69634,2,69688,69702,1,69744,69744,1,69747,69748,1,69759,69761,1,69762,69762,2,69808,69810,2,69811,69814,1,69815,69816,2,69817,69818,1,69821,69821,5,69826,69826,1,69837,69837,5,69888,69890,1,69927,69931,1,69932,69932,2,69933,69940,1,69957,69958,2,70003,70003,1,70016,70017,1,70018,70018,2,70067,70069,2,70070,70078,1,70079,70080,2,70089,70092,1,70094,70094,2,70095,70095,1,70188,70190,2,70191,70193,1,70194,70195,2,70196,70196,1,70197,70197,2,70198,70199,1,70206,70206,1,70209,70209,1,70367,70367,1,70368,70370,2,70371,70378,1,70400,70401,1,70402,70403,2,70459,70460,1,70462,70463,2,70464,70464,1,70465,70468,2,70471,70472,2,70475,70477,2,70487,70487,2,70498,70499,2,70502,70508,1,70512,70516,1,70584,70586,2,70587,70592,1,70594,70594,2,70597,70597,2,70599,70602,2,70604,70605,2,70606,70606,1,70607,70607,2,70608,70608,1,70610,70610,1,70625,70626,1,70709,70711,2,70712,70719,1,70720,70721,2,70722,70724,1,70725,70725,2,70726,70726,1,70750,70750,1,70832,70834,2,70835,70840,1,70841,70841,2,70842,70842,1,70843,70846,2,70847,70848,1,70849,70849,2,70850,70851,1,71087,71089,2,71090,71093,1,71096,71099,2,71100,71101,1,71102,71102,2,71103,71104,1,71132,71133,1,71216,71218,2,71219,71226,1,71227,71228,2,71229,71229,1,71230,71230,2,71231,71232,1,71339,71339,1,71340,71340,2,71341,71341,1,71342,71343,2,71344,71349,1,71350,71350,2,71351,71351,1,71453,71453,1,71454,71454,2,71455,71455,1,71456,71457,2,71458,71461,1,71462,71462,2,71463,71467,1,71724,71726,2,71727,71735,1,71736,71736,2,71737,71738,1,71984,71989,2,71991,71992,2,71995,71996,1,71997,71997,2,71998,71998,1,72e3,72e3,2,72002,72002,2,72003,72003,1,72145,72147,2,72148,72151,1,72154,72155,1,72156,72159,2,72160,72160,1,72164,72164,2,72193,72202,1,72243,72248,1,72249,72249,2,72251,72254,1,72263,72263,1,72273,72278,1,72279,72280,2,72281,72283,1,72330,72342,1,72343,72343,2,72344,72345,1,72544,72544,1,72545,72545,2,72546,72548,1,72549,72549,2,72550,72550,1,72551,72551,2,72751,72751,2,72752,72758,1,72760,72765,1,72766,72766,2,72767,72767,1,72850,72871,1,72873,72873,2,72874,72880,1,72881,72881,2,72882,72883,1,72884,72884,2,72885,72886,1,73009,73014,1,73018,73018,1,73020,73021,1,73023,73029,1,73031,73031,1,73098,73102,2,73104,73105,1,73107,73108,2,73109,73109,1,73110,73110,2,73111,73111,1,73459,73460,1,73461,73462,2,73472,73473,1,73475,73475,2,73524,73525,2,73526,73530,1,73534,73535,2,73536,73536,1,73537,73537,2,73538,73538,1,73562,73562,1,78896,78911,5,78912,78912,1,78919,78933,1,90398,90409,1,90410,90412,2,90413,90415,1,92912,92916,1,92976,92982,1,94031,94031,1,94033,94087,2,94095,94098,1,94180,94180,1,94192,94193,2,113821,113822,1,113824,113827,5,118528,118573,1,118576,118598,1,119141,119142,2,119143,119145,1,119149,119154,2,119155,119162,5,119163,119170,1,119173,119179,1,119210,119213,1,119362,119364,1,121344,121398,1,121403,121452,1,121461,121461,1,121476,121476,1,121499,121503,1,121505,121519,1,122880,122886,1,122888,122904,1,122907,122913,1,122915,122916,1,122918,122922,1,123023,123023,1,123184,123190,1,123566,123566,1,123628,123631,1,124140,124143,1,124398,124399,1,124643,124643,1,124646,124646,1,124654,124655,1,124661,124661,1,125136,125142,1,125252,125258,1,917505,917505,5,917536,917631,5,917760,917999,1],t.t)
B.bW=s([0,64,1,65,90,3,91,96,1,97,122,3,123,169,1,170,170,3,171,185,1,186,186,3,187,191,1,192,214,3,215,215,1,216,246,3,247,247,1,248,696,3,697,735,1,736,740,3,741,745,1,746,747,36,748,767,1,768,879,2,880,883,4,884,884,1,885,887,4,890,893,4,894,894,1,895,895,4,900,900,4,901,901,1,902,902,4,903,903,1,904,906,4,908,908,4,910,929,4,931,993,4,994,1007,55,1008,1023,4,1024,1156,5,1157,1158,2,1159,1327,5,1329,1366,6,1369,1418,6,1421,1423,6,1425,1479,7,1488,1514,7,1519,1524,7,1536,1540,8,1541,1541,1,1542,1547,8,1548,1548,1,1549,1562,8,1563,1563,1,1564,1566,8,1567,1567,1,1568,1599,8,1600,1600,1,1601,1610,8,1611,1621,2,1622,1647,8,1648,1648,2,1649,1756,8,1757,1757,1,1758,1791,8,1792,1805,9,1807,1866,9,1869,1871,9,1872,1919,8,1920,1969,10,1984,2042,66,2045,2047,66,2048,2093,82,2096,2110,82,2112,2139,95,2142,2142,95,2144,2154,9,2160,2193,8,2199,2273,8,2274,2274,1,2275,2303,8,2304,2384,11,2385,2388,2,2389,2403,11,2404,2405,1,2406,2431,11,2432,2435,12,2437,2444,12,2447,2448,12,2451,2472,12,2474,2480,12,2482,2482,12,2486,2489,12,2492,2500,12,2503,2504,12,2507,2510,12,2519,2519,12,2524,2525,12,2527,2531,12,2534,2558,12,2561,2563,13,2565,2570,13,2575,2576,13,2579,2600,13,2602,2608,13,2610,2611,13,2613,2614,13,2616,2617,13,2620,2620,13,2622,2626,13,2631,2632,13,2635,2637,13,2641,2641,13,2649,2652,13,2654,2654,13,2662,2678,13,2689,2691,14,2693,2701,14,2703,2705,14,2707,2728,14,2730,2736,14,2738,2739,14,2741,2745,14,2748,2757,14,2759,2761,14,2763,2765,14,2768,2768,14,2784,2787,14,2790,2801,14,2809,2815,14,2817,2819,15,2821,2828,15,2831,2832,15,2835,2856,15,2858,2864,15,2866,2867,15,2869,2873,15,2876,2884,15,2887,2888,15,2891,2893,15,2901,2903,15,2908,2909,15,2911,2915,15,2918,2935,15,2946,2947,16,2949,2954,16,2958,2960,16,2962,2965,16,2969,2970,16,2972,2972,16,2974,2975,16,2979,2980,16,2984,2986,16,2990,3001,16,3006,3010,16,3014,3016,16,3018,3021,16,3024,3024,16,3031,3031,16,3046,3066,16,3072,3084,17,3086,3088,17,3090,3112,17,3114,3129,17,3132,3140,17,3142,3144,17,3146,3149,17,3157,3158,17,3160,3162,17,3164,3165,17,3168,3171,17,3174,3183,17,3191,3199,17,3200,3212,18,3214,3216,18,3218,3240,18,3242,3251,18,3253,3257,18,3260,3268,18,3270,3272,18,3274,3277,18,3285,3286,18,3292,3294,18,3296,3299,18,3302,3311,18,3313,3315,18,3328,3340,19,3342,3344,19,3346,3396,19,3398,3400,19,3402,3407,19,3412,3427,19,3430,3455,19,3457,3459,20,3461,3478,20,3482,3505,20,3507,3515,20,3517,3517,20,3520,3526,20,3530,3530,20,3535,3540,20,3542,3542,20,3544,3551,20,3558,3567,20,3570,3572,20,3585,3642,21,3647,3647,1,3648,3675,21,3713,3714,22,3716,3716,22,3718,3722,22,3724,3747,22,3749,3749,22,3751,3773,22,3776,3780,22,3782,3782,22,3784,3790,22,3792,3801,22,3804,3807,22,3840,3911,23,3913,3948,23,3953,3991,23,3993,4028,23,4030,4044,23,4046,4052,23,4053,4056,1,4057,4058,23,4096,4255,24,4256,4293,25,4295,4295,25,4301,4301,25,4304,4346,25,4347,4347,1,4348,4351,25,4352,4607,26,4608,4680,27,4682,4685,27,4688,4694,27,4696,4696,27,4698,4701,27,4704,4744,27,4746,4749,27,4752,4784,27,4786,4789,27,4792,4798,27,4800,4800,27,4802,4805,27,4808,4822,27,4824,4880,27,4882,4885,27,4888,4954,27,4957,4988,27,4992,5017,27,5024,5109,28,5112,5117,28,5120,5759,29,5760,5788,30,5792,5866,31,5867,5869,1,5870,5880,31,5888,5909,42,5919,5919,42,5920,5940,43,5941,5942,1,5952,5971,44,5984,5996,45,5998,6000,45,6002,6003,45,6016,6109,32,6112,6121,32,6128,6137,32,6144,6145,33,6146,6147,1,6148,6148,33,6149,6149,1,6150,6169,33,6176,6264,33,6272,6314,33,6320,6389,29,6400,6430,46,6432,6443,46,6448,6459,46,6464,6464,46,6468,6479,46,6480,6509,47,6512,6516,47,6528,6571,56,6576,6601,56,6608,6618,56,6622,6623,56,6624,6655,32,6656,6683,54,6686,6687,54,6688,6750,78,6752,6780,78,6783,6793,78,6800,6809,78,6816,6829,78,6832,6877,2,6880,6891,2,6912,6988,62,6990,7039,62,7040,7103,67,7104,7155,93,7164,7167,93,7168,7223,68,7227,7241,68,7245,7247,68,7248,7295,69,7296,7306,5,7312,7354,25,7357,7359,25,7360,7367,67,7376,7378,2,7379,7379,1,7380,7392,2,7393,7393,1,7394,7400,2,7401,7404,1,7405,7405,2,7406,7411,1,7412,7412,2,7413,7415,1,7416,7417,2,7418,7418,1,7424,7461,3,7462,7466,4,7467,7467,5,7468,7516,3,7517,7521,4,7522,7525,3,7526,7530,4,7531,7543,3,7544,7544,5,7545,7614,3,7615,7615,4,7616,7679,2,7680,7935,3,7936,7957,4,7960,7965,4,7968,8005,4,8008,8013,4,8016,8023,4,8025,8025,4,8027,8027,4,8029,8029,4,8031,8061,4,8064,8116,4,8118,8132,4,8134,8147,4,8150,8155,4,8157,8175,4,8178,8180,4,8182,8190,4,8192,8203,1,8204,8205,2,8206,8292,1,8294,8304,1,8305,8305,3,8308,8318,1,8319,8319,3,8320,8334,1,8336,8348,3,8352,8385,1,8400,8432,2,8448,8485,1,8486,8486,4,8487,8489,1,8490,8491,3,8492,8497,1,8498,8498,3,8499,8525,1,8526,8526,3,8527,8543,1,8544,8584,3,8585,8587,1,8592,9257,1,9280,9290,1,9312,10239,1,10240,10495,53,10496,11123,1,11126,11263,1,11264,11359,57,11360,11391,3,11392,11507,55,11513,11519,55,11520,11557,25,11559,11559,25,11565,11565,25,11568,11623,58,11631,11632,58,11647,11647,58,11648,11670,27,11680,11686,27,11688,11694,27,11696,11702,27,11704,11710,27,11712,11718,27,11720,11726,27,11728,11734,27,11736,11742,27,11744,11775,5,11776,11869,1,11904,11929,37,11931,12019,37,12032,12245,37,12272,12292,1,12293,12293,37,12294,12294,1,12295,12295,37,12296,12320,1,12321,12329,37,12330,12333,2,12334,12335,26,12336,12343,1,12344,12347,37,12348,12351,1,12353,12438,34,12441,12442,2,12443,12444,1,12445,12447,34,12448,12448,1,12449,12538,35,12539,12540,1,12541,12543,35,12549,12591,36,12593,12686,26,12688,12703,1,12704,12735,36,12736,12773,1,12783,12783,1,12784,12799,35,12800,12830,26,12832,12895,1,12896,12926,26,12927,13007,1,13008,13054,35,13055,13055,1,13056,13143,35,13144,13311,1,13312,19903,37,19904,19967,1,19968,40959,37,40960,42124,38,42128,42182,38,42192,42239,83,42240,42539,70,42560,42655,5,42656,42743,84,42752,42785,1,42786,42887,3,42888,42890,1,42891,42972,3,42993,43007,3,43008,43052,59,43056,43065,1,43072,43127,65,43136,43205,71,43214,43225,71,43232,43263,11,43264,43309,72,43310,43310,1,43311,43311,72,43312,43347,73,43359,43359,73,43360,43388,26,43392,43469,85,43471,43471,1,43472,43481,85,43486,43487,85,43488,43518,24,43520,43574,77,43584,43597,77,43600,43609,77,43612,43615,77,43616,43647,24,43648,43714,79,43739,43743,79,43744,43766,86,43777,43782,27,43785,43790,27,43793,43798,27,43808,43814,27,43816,43822,27,43824,43866,3,43867,43867,1,43868,43876,3,43877,43877,4,43878,43881,3,43882,43883,1,43888,43967,28,43968,44013,86,44016,44025,86,44032,55203,26,55216,55238,26,55243,55291,26,63744,64109,37,64112,64217,37,64256,64262,3,64275,64279,6,64285,64310,7,64312,64316,7,64318,64318,7,64320,64321,7,64323,64324,7,64326,64335,7,64336,64829,8,64830,64831,1,64832,64975,8,65008,65023,8,65024,65039,2,65040,65049,1,65056,65069,2,65070,65071,5,65072,65106,1,65108,65126,1,65128,65131,1,65136,65140,8,65142,65276,8,65279,65279,1,65281,65312,1,65313,65338,3,65339,65344,1,65345,65370,3,65371,65381,1,65382,65391,35,65392,65392,1,65393,65437,35,65438,65439,1,65440,65470,26,65474,65479,26,65482,65487,26,65490,65495,26,65498,65500,26,65504,65510,1,65512,65518,1,65529,65533,1,65536,65547,48,65549,65574,48,65576,65594,48,65596,65597,48,65599,65613,48,65616,65629,48,65664,65786,48,65792,65794,1,65799,65843,1,65847,65855,1,65856,65934,4,65936,65948,1,65952,65952,4,66e3,66044,1,66045,66045,2,66176,66204,74,66208,66256,75,66272,66272,2,66273,66299,1,66304,66339,39,66349,66351,39,66352,66378,40,66384,66426,120,66432,66461,49,66463,66463,49,66464,66499,60,66504,66517,60,66560,66639,41,66640,66687,50,66688,66717,51,66720,66729,51,66736,66771,136,66776,66811,136,66816,66855,106,66864,66915,103,66927,66927,103,66928,66938,161,66940,66954,161,66956,66962,161,66964,66965,161,66967,66977,161,66979,66993,161,66995,67001,161,67003,67004,161,67008,67059,169,67072,67382,110,67392,67413,110,67424,67431,110,67456,67461,3,67463,67504,3,67506,67514,3,67584,67589,52,67592,67592,52,67594,67637,52,67639,67640,52,67644,67644,52,67647,67647,52,67648,67669,87,67671,67679,87,67680,67711,118,67712,67742,117,67751,67759,117,67808,67826,128,67828,67829,128,67835,67839,128,67840,67867,64,67871,67871,64,67872,67897,76,67903,67903,76,67904,67929,171,67968,67999,98,68e3,68023,97,68028,68047,97,68050,68095,97,68096,68099,61,68101,68102,61,68108,68115,61,68117,68119,61,68121,68149,61,68152,68154,61,68159,68168,61,68176,68184,61,68192,68223,88,68224,68255,116,68288,68326,112,68331,68342,112,68352,68405,80,68409,68415,80,68416,68437,89,68440,68447,89,68448,68466,90,68472,68479,90,68480,68497,121,68505,68508,121,68521,68527,121,68608,68680,91,68736,68786,130,68800,68850,130,68858,68863,130,68864,68903,146,68912,68921,146,68928,68965,164,68969,68997,164,69006,69007,164,69216,69246,8,69248,69289,156,69291,69293,156,69296,69297,156,69314,69319,8,69328,69336,8,69370,69375,8,69376,69415,148,69424,69465,147,69488,69513,158,69552,69579,153,69600,69622,149,69632,69709,94,69714,69749,94,69759,69759,94,69760,69826,92,69837,69837,92,69840,69864,101,69872,69881,101,69888,69940,96,69942,69959,96,69968,70006,111,70016,70111,100,70113,70132,20,70144,70161,109,70163,70209,109,70272,70278,129,70280,70280,129,70282,70285,129,70287,70301,129,70303,70313,129,70320,70378,123,70384,70393,123,70400,70403,107,70405,70412,107,70415,70416,107,70419,70440,107,70442,70448,107,70450,70451,107,70453,70457,107,70459,70459,2,70460,70468,107,70471,70472,107,70475,70477,107,70480,70480,107,70487,70487,107,70493,70499,107,70502,70508,107,70512,70516,107,70528,70537,170,70539,70539,170,70542,70542,170,70544,70581,170,70583,70592,170,70594,70594,170,70597,70597,170,70599,70602,170,70604,70613,170,70615,70616,170,70625,70626,170,70656,70747,135,70749,70753,135,70784,70855,124,70864,70873,124,71040,71093,122,71096,71133,122,71168,71236,114,71248,71257,114,71264,71276,33,71296,71353,102,71360,71369,102,71376,71395,24,71424,71450,126,71453,71467,126,71472,71494,126,71680,71739,142,71840,71922,125,71935,71935,125,71936,71942,154,71945,71945,154,71948,71955,154,71957,71958,154,71960,71989,154,71991,71992,154,71995,72006,154,72016,72025,154,72096,72103,150,72106,72151,150,72154,72164,150,72192,72263,141,72272,72354,140,72368,72383,29,72384,72440,119,72448,72457,11,72544,72551,100,72640,72673,168,72688,72697,168,72704,72712,133,72714,72758,133,72760,72773,133,72784,72812,133,72816,72847,134,72850,72871,134,72873,72886,134,72960,72966,138,72968,72969,138,72971,73014,138,73018,73018,138,73020,73021,138,73023,73031,138,73040,73049,138,73056,73061,143,73063,73064,143,73066,73102,143,73104,73105,143,73107,73112,143,73120,73129,143,73136,73179,173,73184,73193,173,73440,73464,144,73472,73488,162,73490,73530,162,73534,73562,162,73648,73648,83,73664,73713,16,73727,73727,16,73728,74649,63,74752,74862,63,74864,74868,63,74880,75075,63,77712,77810,157,77824,78933,81,78944,82938,81,82944,83526,127,90368,90425,165,92160,92728,84,92736,92766,115,92768,92777,115,92782,92783,115,92784,92862,159,92864,92873,159,92880,92909,104,92912,92917,104,92928,92997,108,93008,93017,108,93019,93025,108,93027,93047,108,93053,93071,108,93504,93561,166,93760,93850,145,93856,93880,174,93883,93907,174,93952,94026,99,94031,94087,99,94095,94111,99,94176,94176,137,94177,94177,139,94178,94179,37,94180,94180,155,94192,94198,37,94208,101119,137,101120,101589,155,101631,101631,155,101632,101662,137,101760,101874,137,110576,110579,35,110581,110587,35,110589,110590,35,110592,110592,35,110593,110879,34,110880,110882,35,110898,110898,34,110928,110930,34,110933,110933,35,110948,110951,35,110960,111355,139,113664,113770,105,113776,113788,105,113792,113800,105,113808,113817,105,113820,113823,105,113824,113827,1,117760,118012,1,118016,118451,1,118458,118480,1,118496,118512,1,118528,118573,2,118576,118598,2,118608,118723,1,118784,119029,1,119040,119078,1,119081,119142,1,119143,119145,2,119146,119162,1,119163,119170,2,119171,119172,1,119173,119179,2,119180,119209,1,119210,119213,2,119214,119274,1,119296,119365,4,119488,119507,1,119520,119539,1,119552,119638,1,119648,119672,1,119808,119892,1,119894,119964,1,119966,119967,1,119970,119970,1,119973,119974,1,119977,119980,1,119982,119993,1,119995,119995,1,119997,120003,1,120005,120069,1,120071,120074,1,120077,120084,1,120086,120092,1,120094,120121,1,120123,120126,1,120128,120132,1,120134,120134,1,120138,120144,1,120146,120485,1,120488,120779,1,120782,120831,1,120832,121483,131,121499,121503,131,121505,121519,131,122624,122654,3,122661,122666,3,122880,122886,57,122888,122904,57,122907,122913,57,122915,122916,57,122918,122922,57,122928,122989,5,123023,123023,5,123136,123180,151,123184,123197,151,123200,123209,151,123214,123215,151,123536,123566,160,123584,123641,152,123647,123647,152,124112,124153,163,124368,124410,167,124415,124415,167,124608,124638,172,124640,124661,172,124670,124671,172,124896,124902,27,124904,124907,27,124909,124910,27,124912,124926,27,124928,125124,113,125127,125142,113,125184,125259,132,125264,125273,132,125278,125279,132,126065,126132,1,126209,126269,1,126464,126467,8,126469,126495,8,126497,126498,8,126500,126500,8,126503,126503,8,126505,126514,8,126516,126519,8,126521,126521,8,126523,126523,8,126530,126530,8,126535,126535,8,126537,126537,8,126539,126539,8,126541,126543,8,126545,126546,8,126548,126548,8,126551,126551,8,126553,126553,8,126555,126555,8,126557,126557,8,126559,126559,8,126561,126562,8,126564,126564,8,126567,126570,8,126572,126578,8,126580,126583,8,126585,126588,8,126590,126590,8,126592,126601,8,126603,126619,8,126625,126627,8,126629,126633,8,126635,126651,8,126704,126705,8,126976,127019,1,127024,127123,1,127136,127150,1,127153,127167,1,127169,127183,1,127185,127221,1,127232,127405,1,127462,127487,1,127488,127488,34,127489,127490,1,127504,127547,1,127552,127560,1,127568,127569,1,127584,127589,1,127744,128728,1,128732,128748,1,128752,128764,1,128768,128985,1,128992,129003,1,129008,129008,1,129024,129035,1,129040,129095,1,129104,129113,1,129120,129159,1,129168,129197,1,129200,129211,1,129216,129217,1,129232,129240,1,129280,129623,1,129632,129645,1,129648,129660,1,129664,129674,1,129678,129734,1,129736,129736,1,129741,129756,1,129759,129770,1,129775,129784,1,129792,129938,1,129940,130042,1,131072,173791,37,173824,178205,37,178208,183981,37,183984,191456,37,191472,192093,37,194560,195101,37,196608,201546,37,201552,210041,37,917505,917505,1,917536,917631,1,917760,917999,2],t.t)
B.bX=s([32],t.t)
B.bY=s([46,44],t.t)
B.bZ=s([768,788,230,789,789,232,790,793,220,794,794,232,795,795,216,796,800,220,801,802,202,803,806,220,807,808,202,809,819,220,820,824,1,825,828,220,829,836,230,837,837,240,838,838,230,839,841,220,842,844,230,845,846,220,848,850,230,851,854,220,855,855,230,856,856,232,857,858,220,859,859,230,860,860,233,861,862,234,863,863,233,864,865,234,866,866,233,867,879,230,1155,1159,230,1425,1425,220,1426,1429,230,1430,1430,220,1431,1433,230,1434,1434,222,1435,1435,220,1436,1441,230,1442,1447,220,1448,1449,230,1450,1450,220,1451,1452,230,1453,1453,222,1454,1454,228,1455,1455,230,1456,1456,10,1457,1457,11,1458,1458,12,1459,1459,13,1460,1460,14,1461,1461,15,1462,1462,16,1463,1463,17,1464,1464,18,1465,1466,19,1467,1467,20,1468,1468,21,1469,1469,22,1471,1471,23,1473,1473,24,1474,1474,25,1476,1476,230,1477,1477,220,1479,1479,18,1552,1559,230,1560,1560,30,1561,1561,31,1562,1562,32,1611,1611,27,1612,1612,28,1613,1613,29,1614,1614,30,1615,1615,31,1616,1616,32,1617,1617,33,1618,1618,34,1619,1620,230,1621,1622,220,1623,1627,230,1628,1628,220,1629,1630,230,1631,1631,220,1648,1648,35,1750,1756,230,1759,1762,230,1763,1763,220,1764,1764,230,1767,1768,230,1770,1770,220,1771,1772,230,1773,1773,220,1809,1809,36,1840,1840,230,1841,1841,220,1842,1843,230,1844,1844,220,1845,1846,230,1847,1849,220,1850,1850,230,1851,1852,220,1853,1853,230,1854,1854,220,1855,1857,230,1858,1858,220,1859,1859,230,1860,1860,220,1861,1861,230,1862,1862,220,1863,1863,230,1864,1864,220,1865,1866,230,2027,2033,230,2034,2034,220,2035,2035,230,2045,2045,220,2070,2073,230,2075,2083,230,2085,2087,230,2089,2093,230,2137,2139,220,2199,2200,230,2201,2203,220,2204,2207,230,2250,2254,230,2255,2259,220,2260,2273,230,2275,2275,220,2276,2277,230,2278,2278,220,2279,2280,230,2281,2281,220,2282,2284,230,2285,2287,220,2288,2288,27,2289,2289,28,2290,2290,29,2291,2293,230,2294,2294,220,2295,2296,230,2297,2298,220,2299,2303,230,2364,2364,7,2381,2381,9,2385,2385,230,2386,2386,220,2387,2388,230,2492,2492,7,2509,2509,9,2558,2558,230,2620,2620,7,2637,2637,9,2748,2748,7,2765,2765,9,2876,2876,7,2893,2893,9,3021,3021,9,3132,3132,7,3149,3149,9,3157,3157,84,3158,3158,91,3260,3260,7,3277,3277,9,3387,3388,9,3405,3405,9,3530,3530,9,3640,3641,103,3642,3642,9,3656,3659,107,3768,3769,118,3770,3770,9,3784,3787,122,3864,3865,220,3893,3893,220,3895,3895,220,3897,3897,216,3953,3953,129,3954,3954,130,3956,3956,132,3962,3965,130,3968,3968,130,3970,3971,230,3972,3972,9,3974,3975,230,4038,4038,220,4151,4151,7,4153,4154,9,4237,4237,220,4957,4959,230,5908,5909,9,5940,5940,9,6098,6098,9,6109,6109,230,6313,6313,228,6457,6457,222,6458,6458,230,6459,6459,220,6679,6679,230,6680,6680,220,6752,6752,9,6773,6780,230,6783,6783,220,6832,6836,230,6837,6842,220,6843,6844,230,6845,6845,220,6847,6848,220,6849,6850,230,6851,6852,220,6853,6857,230,6858,6858,220,6859,6876,230,6877,6877,220,6880,6885,230,6886,6886,220,6887,6890,230,6891,6891,234,6964,6964,7,6980,6980,9,7019,7019,230,7020,7020,220,7021,7027,230,7082,7083,9,7142,7142,7,7154,7155,9,7223,7223,7,7376,7378,230,7380,7380,1,7381,7385,220,7386,7387,230,7388,7391,220,7392,7392,230,7394,7400,1,7405,7405,220,7412,7412,230,7416,7417,230,7616,7617,230,7618,7618,220,7619,7625,230,7626,7626,220,7627,7628,230,7629,7629,234,7630,7630,214,7631,7631,220,7632,7632,202,7633,7669,230,7670,7670,232,7671,7672,228,7673,7673,220,7674,7674,218,7675,7675,230,7676,7676,233,7677,7677,220,7678,7678,230,7679,7679,220,8400,8401,230,8402,8403,1,8404,8407,230,8408,8410,1,8411,8412,230,8417,8417,230,8421,8422,1,8423,8423,230,8424,8424,220,8425,8425,230,8426,8427,1,8428,8431,220,8432,8432,230,11503,11505,230,11647,11647,9,11744,11775,230,12330,12330,218,12331,12331,228,12332,12332,232,12333,12333,222,12334,12335,224,12441,12442,8,42607,42607,230,42612,42621,230,42654,42655,230,42736,42737,230,43014,43014,9,43052,43052,9,43204,43204,9,43232,43249,230,43307,43309,220,43347,43347,9,43443,43443,7,43456,43456,9,43696,43696,230,43698,43699,230,43700,43700,220,43703,43704,230,43710,43711,230,43713,43713,230,43766,43766,9,44013,44013,9,64286,64286,26,65056,65062,230,65063,65069,220,65070,65071,230,66045,66045,220,66272,66272,220,66422,66426,230,68109,68109,220,68111,68111,230,68152,68152,230,68153,68153,1,68154,68154,220,68159,68159,9,68325,68325,230,68326,68326,220,68900,68903,230,68969,68973,230,69291,69292,230,69370,69371,220,69373,69375,220,69446,69447,220,69448,69450,230,69451,69451,220,69452,69452,230,69453,69456,220,69506,69506,230,69507,69507,220,69508,69508,230,69509,69509,220,69702,69702,9,69744,69744,9,69759,69759,9,69817,69817,9,69818,69818,7,69888,69890,230,69939,69940,9,70003,70003,7,70080,70080,9,70090,70090,7,70197,70197,9,70198,70198,7,70377,70377,7,70378,70378,9,70459,70460,7,70477,70477,9,70502,70508,230,70512,70516,230,70606,70608,9,70722,70722,9,70726,70726,7,70750,70750,230,70850,70850,9,70851,70851,7,71103,71103,9,71104,71104,7,71231,71231,9,71350,71350,9,71351,71351,7,71467,71467,9,71737,71737,9,71738,71738,7,71997,71998,9,72003,72003,7,72160,72160,9,72244,72244,9,72263,72263,9,72345,72345,9,72767,72767,9,73026,73026,7,73028,73029,9,73111,73111,9,73537,73538,9,90415,90415,9,92912,92916,1,92976,92982,230,94192,94193,6,113822,113822,1,119141,119142,216,119143,119145,1,119149,119149,226,119150,119154,216,119163,119170,220,119173,119177,230,119178,119179,220,119210,119213,230,119362,119364,230,122880,122886,230,122888,122904,230,122907,122913,230,122915,122916,230,122918,122922,230,123023,123023,230,123184,123190,230,123566,123566,230,123628,123631,230,124140,124141,232,124142,124142,220,124143,124143,230,124398,124398,230,124399,124399,220,124643,124643,230,124646,124646,230,124654,124655,230,124661,124661,230,125136,125142,220,125252,125257,230,125258,125258,7],t.t)
B.c0=s([173,173,1,847,847,1,1564,1564,1,4447,4448,1,6068,6069,1,6155,6159,1,8203,8207,1,8234,8238,1,8288,8303,1,12644,12644,1,65024,65039,1,65279,65279,1,65440,65440,1,65520,65528,1,113824,113827,1,119155,119162,1,917504,921599,1],t.t)
B.c3=s(["text-transform","text-letter-spacing","text-max-width","text-justify","text-anchor","text-rotate","text-font","icon-anchor"],t.s)
B.N=s([40,41,41,40,60,62,62,60,91,93,93,91,123,125,125,123,171,187,187,171,3898,3899,3899,3898,3900,3901,3901,3900,5787,5788,5788,5787,8249,8250,8250,8249,8261,8262,8262,8261,8317,8318,8318,8317,8333,8334,8334,8333,8712,8715,8713,8716,8714,8717,8715,8712,8716,8713,8717,8714,8725,10741,8735,11262,8736,10659,8737,10651,8738,10656,8740,10990,8764,8765,8765,8764,8771,8909,8773,8780,8780,8773,8786,8787,8787,8786,8788,8789,8789,8788,8804,8805,8805,8804,8806,8807,8807,8806,8808,8809,8809,8808,8810,8811,8811,8810,8814,8815,8815,8814,8816,8817,8817,8816,8818,8819,8819,8818,8820,8821,8821,8820,8822,8823,8823,8822,8824,8825,8825,8824,8826,8827,8827,8826,8828,8829,8829,8828,8830,8831,8831,8830,8832,8833,8833,8832,8834,8835,8835,8834,8836,8837,8837,8836,8838,8839,8839,8838,8840,8841,8841,8840,8842,8843,8843,8842,8847,8848,8848,8847,8849,8850,8850,8849,8856,10680,8866,8867,8867,8866,8870,10974,8872,10980,8873,10979,8875,10981,8880,8881,8881,8880,8882,8883,8883,8882,8884,8885,8885,8884,8886,8887,8887,8886,8888,10204,8905,8906,8906,8905,8907,8908,8908,8907,8909,8771,8912,8913,8913,8912,8918,8919,8919,8918,8920,8921,8921,8920,8922,8923,8923,8922,8924,8925,8925,8924,8926,8927,8927,8926,8928,8929,8929,8928,8930,8931,8931,8930,8932,8933,8933,8932,8934,8935,8935,8934,8936,8937,8937,8936,8938,8939,8939,8938,8940,8941,8941,8940,8944,8945,8945,8944,8946,8954,8947,8955,8948,8956,8950,8957,8951,8958,8954,8946,8955,8947,8956,8948,8957,8950,8958,8951,8968,8969,8969,8968,8970,8971,8971,8970,9001,9002,9002,9001,10088,10089,10089,10088,10090,10091,10091,10090,10092,10093,10093,10092,10094,10095,10095,10094,10096,10097,10097,10096,10098,10099,10099,10098,10100,10101,10101,10100,10179,10180,10180,10179,10181,10182,10182,10181,10184,10185,10185,10184,10187,10189,10189,10187,10197,10198,10198,10197,10204,8888,10205,10206,10206,10205,10210,10211,10211,10210,10212,10213,10213,10212,10214,10215,10215,10214,10216,10217,10217,10216,10218,10219,10219,10218,10220,10221,10221,10220,10222,10223,10223,10222,10627,10628,10628,10627,10629,10630,10630,10629,10631,10632,10632,10631,10633,10634,10634,10633,10635,10636,10636,10635,10637,10640,10638,10639,10639,10638,10640,10637,10641,10642,10642,10641,10643,10644,10644,10643,10645,10646,10646,10645,10647,10648,10648,10647,10651,8737,10656,8738,10659,8736,10660,10661,10661,10660,10664,10665,10665,10664,10666,10667,10667,10666,10668,10669,10669,10668,10670,10671,10671,10670,10680,8856,10688,10689,10689,10688,10692,10693,10693,10692,10703,10704,10704,10703,10705,10706,10706,10705,10708,10709,10709,10708,10712,10713,10713,10712,10714,10715,10715,10714,10728,10729,10729,10728,10741,8725,10744,10745,10745,10744,10748,10749,10749,10748,10795,10796,10796,10795,10797,10798,10798,10797,10804,10805,10805,10804,10812,10813,10813,10812,10852,10853,10853,10852,10873,10874,10874,10873,10875,10876,10876,10875,10877,10878,10878,10877,10879,10880,10880,10879,10881,10882,10882,10881,10883,10884,10884,10883,10885,10886,10886,10885,10887,10888,10888,10887,10889,10890,10890,10889,10891,10892,10892,10891,10893,10894,10894,10893,10895,10896,10896,10895,10897,10898,10898,10897,10899,10900,10900,10899,10901,10902,10902,10901,10903,10904,10904,10903,10905,10906,10906,10905,10907,10908,10908,10907,10909,10910,10910,10909,10911,10912,10912,10911,10913,10914,10914,10913,10918,10919,10919,10918,10920,10921,10921,10920,10922,10923,10923,10922,10924,10925,10925,10924,10927,10928,10928,10927,10929,10930,10930,10929,10931,10932,10932,10931,10933,10934,10934,10933,10935,10936,10936,10935,10937,10938,10938,10937,10939,10940,10940,10939,10941,10942,10942,10941,10943,10944,10944,10943,10945,10946,10946,10945,10947,10948,10948,10947,10949,10950,10950,10949,10951,10952,10952,10951,10953,10954,10954,10953,10955,10956,10956,10955,10957,10958,10958,10957,10959,10960,10960,10959,10961,10962,10962,10961,10963,10964,10964,10963,10965,10966,10966,10965,10974,8870,10979,8873,10980,8872,10981,8875,10988,10989,10989,10988,10990,8740,10999,11e3,11e3,10999,11001,11002,11002,11001,11262,8735,11778,11779,11779,11778,11780,11781,11781,11780,11785,11786,11786,11785,11788,11789,11789,11788,11804,11805,11805,11804,11808,11809,11809,11808,11810,11811,11811,11810,11812,11813,11813,11812,11814,11815,11815,11814,11816,11817,11817,11816,11861,11862,11862,11861,11863,11864,11864,11863,11865,11866,11866,11865,11867,11868,11868,11867,12296,12297,12297,12296,12298,12299,12299,12298,12300,12301,12301,12300,12302,12303,12303,12302,12304,12305,12305,12304,12308,12309,12309,12308,12310,12311,12311,12310,12312,12313,12313,12312,12314,12315,12315,12314,65113,65114,65114,65113,65115,65116,65116,65115,65117,65118,65118,65117,65124,65125,65125,65124,65288,65289,65289,65288,65308,65310,65310,65308,65339,65341,65341,65339,65371,65373,65373,65371,65375,65376,65376,65375,65378,65379,65379,65378],t.t)
B.O=s([60,824,8814,61,824,8800,62,824,8815,65,768,192,65,769,193,65,770,194,65,771,195,65,772,256,65,774,258,65,775,550,65,776,196,65,777,7842,65,778,197,65,780,461,65,783,512,65,785,514,65,803,7840,65,805,7680,65,808,260,66,775,7682,66,803,7684,66,817,7686,67,769,262,67,770,264,67,775,266,67,780,268,67,807,199,68,775,7690,68,780,270,68,803,7692,68,807,7696,68,813,7698,68,817,7694,69,768,200,69,769,201,69,770,202,69,771,7868,69,772,274,69,774,276,69,775,278,69,776,203,69,777,7866,69,780,282,69,783,516,69,785,518,69,803,7864,69,807,552,69,808,280,69,813,7704,69,816,7706,70,775,7710,71,769,500,71,770,284,71,772,7712,71,774,286,71,775,288,71,780,486,71,807,290,72,770,292,72,775,7714,72,776,7718,72,780,542,72,803,7716,72,807,7720,72,814,7722,73,768,204,73,769,205,73,770,206,73,771,296,73,772,298,73,774,300,73,775,304,73,776,207,73,777,7880,73,780,463,73,783,520,73,785,522,73,803,7882,73,808,302,73,816,7724,74,770,308,75,769,7728,75,780,488,75,803,7730,75,807,310,75,817,7732,76,769,313,76,780,317,76,803,7734,76,807,315,76,813,7740,76,817,7738,77,769,7742,77,775,7744,77,803,7746,78,768,504,78,769,323,78,771,209,78,775,7748,78,780,327,78,803,7750,78,807,325,78,813,7754,78,817,7752,79,768,210,79,769,211,79,770,212,79,771,213,79,772,332,79,774,334,79,775,558,79,776,214,79,777,7886,79,779,336,79,780,465,79,783,524,79,785,526,79,795,416,79,803,7884,79,808,490,80,769,7764,80,775,7766,82,769,340,82,775,7768,82,780,344,82,783,528,82,785,530,82,803,7770,82,807,342,82,817,7774,83,769,346,83,770,348,83,775,7776,83,780,352,83,803,7778,83,806,536,83,807,350,84,775,7786,84,780,356,84,803,7788,84,806,538,84,807,354,84,813,7792,84,817,7790,85,768,217,85,769,218,85,770,219,85,771,360,85,772,362,85,774,364,85,776,220,85,777,7910,85,778,366,85,779,368,85,780,467,85,783,532,85,785,534,85,795,431,85,803,7908,85,804,7794,85,808,370,85,813,7798,85,816,7796,86,771,7804,86,803,7806,87,768,7808,87,769,7810,87,770,372,87,775,7814,87,776,7812,87,803,7816,88,775,7818,88,776,7820,89,768,7922,89,769,221,89,770,374,89,771,7928,89,772,562,89,775,7822,89,776,376,89,777,7926,89,803,7924,90,769,377,90,770,7824,90,775,379,90,780,381,90,803,7826,90,817,7828,97,768,224,97,769,225,97,770,226,97,771,227,97,772,257,97,774,259,97,775,551,97,776,228,97,777,7843,97,778,229,97,780,462,97,783,513,97,785,515,97,803,7841,97,805,7681,97,808,261,98,775,7683,98,803,7685,98,817,7687,99,769,263,99,770,265,99,775,267,99,780,269,99,807,231,100,775,7691,100,780,271,100,803,7693,100,807,7697,100,813,7699,100,817,7695,101,768,232,101,769,233,101,770,234,101,771,7869,101,772,275,101,774,277,101,775,279,101,776,235,101,777,7867,101,780,283,101,783,517,101,785,519,101,803,7865,101,807,553,101,808,281,101,813,7705,101,816,7707,102,775,7711,103,769,501,103,770,285,103,772,7713,103,774,287,103,775,289,103,780,487,103,807,291,104,770,293,104,775,7715,104,776,7719,104,780,543,104,803,7717,104,807,7721,104,814,7723,104,817,7830,105,768,236,105,769,237,105,770,238,105,771,297,105,772,299,105,774,301,105,776,239,105,777,7881,105,780,464,105,783,521,105,785,523,105,803,7883,105,808,303,105,816,7725,106,770,309,106,780,496,107,769,7729,107,780,489,107,803,7731,107,807,311,107,817,7733,108,769,314,108,780,318,108,803,7735,108,807,316,108,813,7741,108,817,7739,109,769,7743,109,775,7745,109,803,7747,110,768,505,110,769,324,110,771,241,110,775,7749,110,780,328,110,803,7751,110,807,326,110,813,7755,110,817,7753,111,768,242,111,769,243,111,770,244,111,771,245,111,772,333,111,774,335,111,775,559,111,776,246,111,777,7887,111,779,337,111,780,466,111,783,525,111,785,527,111,795,417,111,803,7885,111,808,491,112,769,7765,112,775,7767,114,769,341,114,775,7769,114,780,345,114,783,529,114,785,531,114,803,7771,114,807,343,114,817,7775,115,769,347,115,770,349,115,775,7777,115,780,353,115,803,7779,115,806,537,115,807,351,116,775,7787,116,776,7831,116,780,357,116,803,7789,116,806,539,116,807,355,116,813,7793,116,817,7791,117,768,249,117,769,250,117,770,251,117,771,361,117,772,363,117,774,365,117,776,252,117,777,7911,117,778,367,117,779,369,117,780,468,117,783,533,117,785,535,117,795,432,117,803,7909,117,804,7795,117,808,371,117,813,7799,117,816,7797,118,771,7805,118,803,7807,119,768,7809,119,769,7811,119,770,373,119,775,7815,119,776,7813,119,778,7832,119,803,7817,120,775,7819,120,776,7821,121,768,7923,121,769,253,121,770,375,121,771,7929,121,772,563,121,775,7823,121,776,255,121,777,7927,121,778,7833,121,803,7925,122,769,378,122,770,7825,122,775,380,122,780,382,122,803,7827,122,817,7829,168,768,8173,168,769,901,168,834,8129,194,768,7846,194,769,7844,194,771,7850,194,777,7848,196,772,478,197,769,506,198,769,508,198,772,482,199,769,7688,202,768,7872,202,769,7870,202,771,7876,202,777,7874,207,769,7726,212,768,7890,212,769,7888,212,771,7894,212,777,7892,213,769,7756,213,772,556,213,776,7758,214,772,554,216,769,510,220,768,475,220,769,471,220,772,469,220,780,473,226,768,7847,226,769,7845,226,771,7851,226,777,7849,228,772,479,229,769,507,230,769,509,230,772,483,231,769,7689,234,768,7873,234,769,7871,234,771,7877,234,777,7875,239,769,7727,244,768,7891,244,769,7889,244,771,7895,244,777,7893,245,769,7757,245,772,557,245,776,7759,246,772,555,248,769,511,252,768,476,252,769,472,252,772,470,252,780,474,258,768,7856,258,769,7854,258,771,7860,258,777,7858,259,768,7857,259,769,7855,259,771,7861,259,777,7859,274,768,7700,274,769,7702,275,768,7701,275,769,7703,332,768,7760,332,769,7762,333,768,7761,333,769,7763,346,775,7780,347,775,7781,352,775,7782,353,775,7783,360,769,7800,361,769,7801,362,776,7802,363,776,7803,383,775,7835,416,768,7900,416,769,7898,416,771,7904,416,777,7902,416,803,7906,417,768,7901,417,769,7899,417,771,7905,417,777,7903,417,803,7907,431,768,7914,431,769,7912,431,771,7918,431,777,7916,431,803,7920,432,768,7915,432,769,7913,432,771,7919,432,777,7917,432,803,7921,439,780,494,490,772,492,491,772,493,550,772,480,551,772,481,552,774,7708,553,774,7709,558,772,560,559,772,561,658,780,495,913,768,8122,913,769,902,913,772,8121,913,774,8120,913,787,7944,913,788,7945,913,837,8124,917,768,8136,917,769,904,917,787,7960,917,788,7961,919,768,8138,919,769,905,919,787,7976,919,788,7977,919,837,8140,921,768,8154,921,769,906,921,772,8153,921,774,8152,921,776,938,921,787,7992,921,788,7993,927,768,8184,927,769,908,927,787,8008,927,788,8009,929,788,8172,933,768,8170,933,769,910,933,772,8169,933,774,8168,933,776,939,933,788,8025,937,768,8186,937,769,911,937,787,8040,937,788,8041,937,837,8188,940,837,8116,942,837,8132,945,768,8048,945,769,940,945,772,8113,945,774,8112,945,787,7936,945,788,7937,945,834,8118,945,837,8115,949,768,8050,949,769,941,949,787,7952,949,788,7953,951,768,8052,951,769,942,951,787,7968,951,788,7969,951,834,8134,951,837,8131,953,768,8054,953,769,943,953,772,8145,953,774,8144,953,776,970,953,787,7984,953,788,7985,953,834,8150,959,768,8056,959,769,972,959,787,8000,959,788,8001,961,787,8164,961,788,8165,965,768,8058,965,769,973,965,772,8161,965,774,8160,965,776,971,965,787,8016,965,788,8017,965,834,8166,969,768,8060,969,769,974,969,787,8032,969,788,8033,969,834,8182,969,837,8179,970,768,8146,970,769,912,970,834,8151,971,768,8162,971,769,944,971,834,8167,974,837,8180,978,769,979,978,776,980,1030,776,1031,1040,774,1232,1040,776,1234,1043,769,1027,1045,768,1024,1045,774,1238,1045,776,1025,1046,774,1217,1046,776,1244,1047,776,1246,1048,768,1037,1048,772,1250,1048,774,1049,1048,776,1252,1050,769,1036,1054,776,1254,1059,772,1262,1059,774,1038,1059,776,1264,1059,779,1266,1063,776,1268,1067,776,1272,1069,776,1260,1072,774,1233,1072,776,1235,1075,769,1107,1077,768,1104,1077,774,1239,1077,776,1105,1078,774,1218,1078,776,1245,1079,776,1247,1080,768,1117,1080,772,1251,1080,774,1081,1080,776,1253,1082,769,1116,1086,776,1255,1091,772,1263,1091,774,1118,1091,776,1265,1091,779,1267,1095,776,1269,1099,776,1273,1101,776,1261,1110,776,1111,1140,783,1142,1141,783,1143,1240,776,1242,1241,776,1243,1256,776,1258,1257,776,1259,1575,1619,1570,1575,1620,1571,1575,1621,1573,1608,1620,1572,1610,1620,1574,1729,1620,1730,1746,1620,1747,1749,1620,1728,2344,2364,2345,2352,2364,2353,2355,2364,2356,2503,2494,2507,2503,2519,2508,2887,2878,2891,2887,2902,2888,2887,2903,2892,2962,3031,2964,3014,3006,3018,3014,3031,3020,3015,3006,3019,3142,3158,3144,3263,3285,3264,3270,3266,3274,3270,3285,3271,3270,3286,3272,3274,3285,3275,3398,3390,3402,3398,3415,3404,3399,3390,3403,3545,3530,3546,3545,3535,3548,3545,3551,3550,3548,3530,3549,4133,4142,4134,6917,6965,6918,6919,6965,6920,6921,6965,6922,6923,6965,6924,6925,6965,6926,6929,6965,6930,6970,6965,6971,6972,6965,6973,6974,6965,6976,6975,6965,6977,6978,6965,6979,7734,772,7736,7735,772,7737,7770,772,7772,7771,772,7773,7778,775,7784,7779,775,7785,7840,770,7852,7840,774,7862,7841,770,7853,7841,774,7863,7864,770,7878,7865,770,7879,7884,770,7896,7885,770,7897,7936,768,7938,7936,769,7940,7936,834,7942,7936,837,8064,7937,768,7939,7937,769,7941,7937,834,7943,7937,837,8065,7938,837,8066,7939,837,8067,7940,837,8068,7941,837,8069,7942,837,8070,7943,837,8071,7944,768,7946,7944,769,7948,7944,834,7950,7944,837,8072,7945,768,7947,7945,769,7949,7945,834,7951,7945,837,8073,7946,837,8074,7947,837,8075,7948,837,8076,7949,837,8077,7950,837,8078,7951,837,8079,7952,768,7954,7952,769,7956,7953,768,7955,7953,769,7957,7960,768,7962,7960,769,7964,7961,768,7963,7961,769,7965,7968,768,7970,7968,769,7972,7968,834,7974,7968,837,8080,7969,768,7971,7969,769,7973,7969,834,7975,7969,837,8081,7970,837,8082,7971,837,8083,7972,837,8084,7973,837,8085,7974,837,8086,7975,837,8087,7976,768,7978,7976,769,7980,7976,834,7982,7976,837,8088,7977,768,7979,7977,769,7981,7977,834,7983,7977,837,8089,7978,837,8090,7979,837,8091,7980,837,8092,7981,837,8093,7982,837,8094,7983,837,8095,7984,768,7986,7984,769,7988,7984,834,7990,7985,768,7987,7985,769,7989,7985,834,7991,7992,768,7994,7992,769,7996,7992,834,7998,7993,768,7995,7993,769,7997,7993,834,7999,8000,768,8002,8000,769,8004,8001,768,8003,8001,769,8005,8008,768,8010,8008,769,8012,8009,768,8011,8009,769,8013,8016,768,8018,8016,769,8020,8016,834,8022,8017,768,8019,8017,769,8021,8017,834,8023,8025,768,8027,8025,769,8029,8025,834,8031,8032,768,8034,8032,769,8036,8032,834,8038,8032,837,8096,8033,768,8035,8033,769,8037,8033,834,8039,8033,837,8097,8034,837,8098,8035,837,8099,8036,837,8100,8037,837,8101,8038,837,8102,8039,837,8103,8040,768,8042,8040,769,8044,8040,834,8046,8040,837,8104,8041,768,8043,8041,769,8045,8041,834,8047,8041,837,8105,8042,837,8106,8043,837,8107,8044,837,8108,8045,837,8109,8046,837,8110,8047,837,8111,8048,837,8114,8052,837,8130,8060,837,8178,8118,837,8119,8127,768,8141,8127,769,8142,8127,834,8143,8134,837,8135,8182,837,8183,8190,768,8157,8190,769,8158,8190,834,8159,8592,824,8602,8594,824,8603,8596,824,8622,8656,824,8653,8658,824,8655,8660,824,8654,8707,824,8708,8712,824,8713,8715,824,8716,8739,824,8740,8741,824,8742,8764,824,8769,8771,824,8772,8773,824,8775,8776,824,8777,8781,824,8813,8801,824,8802,8804,824,8816,8805,824,8817,8818,824,8820,8819,824,8821,8822,824,8824,8823,824,8825,8826,824,8832,8827,824,8833,8828,824,8928,8829,824,8929,8834,824,8836,8835,824,8837,8838,824,8840,8839,824,8841,8849,824,8930,8850,824,8931,8866,824,8876,8872,824,8877,8873,824,8878,8875,824,8879,8882,824,8938,8883,824,8939,8884,824,8940,8885,824,8941,12358,12441,12436,12363,12441,12364,12365,12441,12366,12367,12441,12368,12369,12441,12370,12371,12441,12372,12373,12441,12374,12375,12441,12376,12377,12441,12378,12379,12441,12380,12381,12441,12382,12383,12441,12384,12385,12441,12386,12388,12441,12389,12390,12441,12391,12392,12441,12393,12399,12441,12400,12399,12442,12401,12402,12441,12403,12402,12442,12404,12405,12441,12406,12405,12442,12407,12408,12441,12409,12408,12442,12410,12411,12441,12412,12411,12442,12413,12445,12441,12446,12454,12441,12532,12459,12441,12460,12461,12441,12462,12463,12441,12464,12465,12441,12466,12467,12441,12468,12469,12441,12470,12471,12441,12472,12473,12441,12474,12475,12441,12476,12477,12441,12478,12479,12441,12480,12481,12441,12482,12484,12441,12485,12486,12441,12487,12488,12441,12489,12495,12441,12496,12495,12442,12497,12498,12441,12499,12498,12442,12500,12501,12441,12502,12501,12442,12503,12504,12441,12505,12504,12442,12506,12507,12441,12508,12507,12442,12509,12527,12441,12535,12528,12441,12536,12529,12441,12537,12530,12441,12538,12541,12441,12542,67026,775,67017,67034,775,67044,69785,69818,69786,69787,69818,69788,69797,69818,69803,69937,69927,69934,69938,69927,69935,70471,70462,70475,70471,70487,70476,70530,70601,70531,70532,70587,70533,70539,70594,70542,70544,70601,70545,70594,70584,70599,70594,70594,70597,70594,70601,70600,70841,70832,70844,70841,70842,70843,70841,70845,70846,71096,71087,71098,71097,71087,71099,71989,71984,71992,90398,90398,90401,90398,90399,90403,90398,90400,90405,90398,90409,90402,90401,90399,90406,90401,90400,90408,90402,90399,90407,90409,90399,90404,93539,93543,93545,93543,93543,93544,93545,93543,93546],t.t)
B.aO=s([1570,65269,65270,0,0,1571,65271,65272,0,0,1573,65273,65274,0,0,1575,65275,65276,0,0,1609,64579,64646,0,0],t.t)
B.c6=s(["","@2x"],t.s)
B.c8=s(["abvm","blwm","ccmp","locl","mark","mkmk","rlig","calt","clig","curs","dist","kern","liga","rclt"],t.s)
B.c9=s(["line-color","line-opacity","line-width","line-gap-width","line-offset","line-blur","line-pattern","line-dasharray"],t.s)
B.ca=s(["heatmap-weight","heatmap-radius"],t.s)
B.e6=new A.f(3,10)
B.d2=new A.f(0,6)
B.d0=new A.f(0,4)
B.e5=new A.f(3,1)
B.d_=new A.f(0,3)
B.cZ=new A.f(0,2)
B.b1=new A.f(0,1)
B.au=new A.f(0,0)
B.b2=new A.f(3,0)
B.cb=s([B.e6,B.d2,B.d0,B.e5,B.d_,B.cZ,B.b1,B.au,B.b2],t.A)
B.U=s([192,65,768,193,65,769,194,65,770,195,65,771,196,65,776,197,65,778,199,67,807,200,69,768,201,69,769,202,69,770,203,69,776,204,73,768,205,73,769,206,73,770,207,73,776,209,78,771,210,79,768,211,79,769,212,79,770,213,79,771,214,79,776,217,85,768,218,85,769,219,85,770,220,85,776,221,89,769,224,97,768,225,97,769,226,97,770,227,97,771,228,97,776,229,97,778,231,99,807,232,101,768,233,101,769,234,101,770,235,101,776,236,105,768,237,105,769,238,105,770,239,105,776,241,110,771,242,111,768,243,111,769,244,111,770,245,111,771,246,111,776,249,117,768,250,117,769,251,117,770,252,117,776,253,121,769,255,121,776,256,65,772,257,97,772,258,65,774,259,97,774,260,65,808,261,97,808,262,67,769,263,99,769,264,67,770,265,99,770,266,67,775,267,99,775,268,67,780,269,99,780,270,68,780,271,100,780,274,69,772,275,101,772,276,69,774,277,101,774,278,69,775,279,101,775,280,69,808,281,101,808,282,69,780,283,101,780,284,71,770,285,103,770,286,71,774,287,103,774,288,71,775,289,103,775,290,71,807,291,103,807,292,72,770,293,104,770,296,73,771,297,105,771,298,73,772,299,105,772,300,73,774,301,105,774,302,73,808,303,105,808,304,73,775,308,74,770,309,106,770,310,75,807,311,107,807,313,76,769,314,108,769,315,76,807,316,108,807,317,76,780,318,108,780,323,78,769,324,110,769,325,78,807,326,110,807,327,78,780,328,110,780,332,79,772,333,111,772,334,79,774,335,111,774,336,79,779,337,111,779,340,82,769,341,114,769,342,82,807,343,114,807,344,82,780,345,114,780,346,83,769,347,115,769,348,83,770,349,115,770,350,83,807,351,115,807,352,83,780,353,115,780,354,84,807,355,116,807,356,84,780,357,116,780,360,85,771,361,117,771,362,85,772,363,117,772,364,85,774,365,117,774,366,85,778,367,117,778,368,85,779,369,117,779,370,85,808,371,117,808,372,87,770,373,119,770,374,89,770,375,121,770,376,89,776,377,90,769,378,122,769,379,90,775,380,122,775,381,90,780,382,122,780,416,79,795,417,111,795,431,85,795,432,117,795,461,65,780,462,97,780,463,73,780,464,105,780,465,79,780,466,111,780,467,85,780,468,117,780,469,220,772,470,252,772,471,220,769,472,252,769,473,220,780,474,252,780,475,220,768,476,252,768,478,196,772,479,228,772,480,550,772,481,551,772,482,198,772,483,230,772,486,71,780,487,103,780,488,75,780,489,107,780,490,79,808,491,111,808,492,490,772,493,491,772,494,439,780,495,658,780,496,106,780,500,71,769,501,103,769,504,78,768,505,110,768,506,197,769,507,229,769,508,198,769,509,230,769,510,216,769,511,248,769,512,65,783,513,97,783,514,65,785,515,97,785,516,69,783,517,101,783,518,69,785,519,101,785,520,73,783,521,105,783,522,73,785,523,105,785,524,79,783,525,111,783,526,79,785,527,111,785,528,82,783,529,114,783,530,82,785,531,114,785,532,85,783,533,117,783,534,85,785,535,117,785,536,83,806,537,115,806,538,84,806,539,116,806,542,72,780,543,104,780,550,65,775,551,97,775,552,69,807,553,101,807,554,214,772,555,246,772,556,213,772,557,245,772,558,79,775,559,111,775,560,558,772,561,559,772,562,89,772,563,121,772,832,768,0,833,769,0,835,787,0,836,776,769,884,697,0,894,59,0,901,168,769,902,913,769,903,183,0,904,917,769,905,919,769,906,921,769,908,927,769,910,933,769,911,937,769,912,970,769,938,921,776,939,933,776,940,945,769,941,949,769,942,951,769,943,953,769,944,971,769,970,953,776,971,965,776,972,959,769,973,965,769,974,969,769,979,978,769,980,978,776,1024,1045,768,1025,1045,776,1027,1043,769,1031,1030,776,1036,1050,769,1037,1048,768,1038,1059,774,1049,1048,774,1081,1080,774,1104,1077,768,1105,1077,776,1107,1075,769,1111,1110,776,1116,1082,769,1117,1080,768,1118,1091,774,1142,1140,783,1143,1141,783,1217,1046,774,1218,1078,774,1232,1040,774,1233,1072,774,1234,1040,776,1235,1072,776,1238,1045,774,1239,1077,774,1242,1240,776,1243,1241,776,1244,1046,776,1245,1078,776,1246,1047,776,1247,1079,776,1250,1048,772,1251,1080,772,1252,1048,776,1253,1080,776,1254,1054,776,1255,1086,776,1258,1256,776,1259,1257,776,1260,1069,776,1261,1101,776,1262,1059,772,1263,1091,772,1264,1059,776,1265,1091,776,1266,1059,779,1267,1091,779,1268,1063,776,1269,1095,776,1272,1067,776,1273,1099,776,1570,1575,1619,1571,1575,1620,1572,1608,1620,1573,1575,1621,1574,1610,1620,1728,1749,1620,1730,1729,1620,1747,1746,1620,2345,2344,2364,2353,2352,2364,2356,2355,2364,2392,2325,2364,2393,2326,2364,2394,2327,2364,2395,2332,2364,2396,2337,2364,2397,2338,2364,2398,2347,2364,2399,2351,2364,2507,2503,2494,2508,2503,2519,2524,2465,2492,2525,2466,2492,2527,2479,2492,2611,2610,2620,2614,2616,2620,2649,2582,2620,2650,2583,2620,2651,2588,2620,2654,2603,2620,2888,2887,2902,2891,2887,2878,2892,2887,2903,2908,2849,2876,2909,2850,2876,2964,2962,3031,3018,3014,3006,3019,3015,3006,3020,3014,3031,3144,3142,3158,3264,3263,3285,3271,3270,3285,3272,3270,3286,3274,3270,3266,3275,3274,3285,3402,3398,3390,3403,3399,3390,3404,3398,3415,3546,3545,3530,3548,3545,3535,3549,3548,3530,3550,3545,3551,3907,3906,4023,3917,3916,4023,3922,3921,4023,3927,3926,4023,3932,3931,4023,3945,3904,4021,3955,3953,3954,3957,3953,3956,3958,4018,3968,3960,4019,3968,3969,3953,3968,3987,3986,4023,3997,3996,4023,4002,4001,4023,4007,4006,4023,4012,4011,4023,4025,3984,4021,4134,4133,4142,6918,6917,6965,6920,6919,6965,6922,6921,6965,6924,6923,6965,6926,6925,6965,6930,6929,6965,6971,6970,6965,6973,6972,6965,6976,6974,6965,6977,6975,6965,6979,6978,6965,7680,65,805,7681,97,805,7682,66,775,7683,98,775,7684,66,803,7685,98,803,7686,66,817,7687,98,817,7688,199,769,7689,231,769,7690,68,775,7691,100,775,7692,68,803,7693,100,803,7694,68,817,7695,100,817,7696,68,807,7697,100,807,7698,68,813,7699,100,813,7700,274,768,7701,275,768,7702,274,769,7703,275,769,7704,69,813,7705,101,813,7706,69,816,7707,101,816,7708,552,774,7709,553,774,7710,70,775,7711,102,775,7712,71,772,7713,103,772,7714,72,775,7715,104,775,7716,72,803,7717,104,803,7718,72,776,7719,104,776,7720,72,807,7721,104,807,7722,72,814,7723,104,814,7724,73,816,7725,105,816,7726,207,769,7727,239,769,7728,75,769,7729,107,769,7730,75,803,7731,107,803,7732,75,817,7733,107,817,7734,76,803,7735,108,803,7736,7734,772,7737,7735,772,7738,76,817,7739,108,817,7740,76,813,7741,108,813,7742,77,769,7743,109,769,7744,77,775,7745,109,775,7746,77,803,7747,109,803,7748,78,775,7749,110,775,7750,78,803,7751,110,803,7752,78,817,7753,110,817,7754,78,813,7755,110,813,7756,213,769,7757,245,769,7758,213,776,7759,245,776,7760,332,768,7761,333,768,7762,332,769,7763,333,769,7764,80,769,7765,112,769,7766,80,775,7767,112,775,7768,82,775,7769,114,775,7770,82,803,7771,114,803,7772,7770,772,7773,7771,772,7774,82,817,7775,114,817,7776,83,775,7777,115,775,7778,83,803,7779,115,803,7780,346,775,7781,347,775,7782,352,775,7783,353,775,7784,7778,775,7785,7779,775,7786,84,775,7787,116,775,7788,84,803,7789,116,803,7790,84,817,7791,116,817,7792,84,813,7793,116,813,7794,85,804,7795,117,804,7796,85,816,7797,117,816,7798,85,813,7799,117,813,7800,360,769,7801,361,769,7802,362,776,7803,363,776,7804,86,771,7805,118,771,7806,86,803,7807,118,803,7808,87,768,7809,119,768,7810,87,769,7811,119,769,7812,87,776,7813,119,776,7814,87,775,7815,119,775,7816,87,803,7817,119,803,7818,88,775,7819,120,775,7820,88,776,7821,120,776,7822,89,775,7823,121,775,7824,90,770,7825,122,770,7826,90,803,7827,122,803,7828,90,817,7829,122,817,7830,104,817,7831,116,776,7832,119,778,7833,121,778,7835,383,775,7840,65,803,7841,97,803,7842,65,777,7843,97,777,7844,194,769,7845,226,769,7846,194,768,7847,226,768,7848,194,777,7849,226,777,7850,194,771,7851,226,771,7852,7840,770,7853,7841,770,7854,258,769,7855,259,769,7856,258,768,7857,259,768,7858,258,777,7859,259,777,7860,258,771,7861,259,771,7862,7840,774,7863,7841,774,7864,69,803,7865,101,803,7866,69,777,7867,101,777,7868,69,771,7869,101,771,7870,202,769,7871,234,769,7872,202,768,7873,234,768,7874,202,777,7875,234,777,7876,202,771,7877,234,771,7878,7864,770,7879,7865,770,7880,73,777,7881,105,777,7882,73,803,7883,105,803,7884,79,803,7885,111,803,7886,79,777,7887,111,777,7888,212,769,7889,244,769,7890,212,768,7891,244,768,7892,212,777,7893,244,777,7894,212,771,7895,244,771,7896,7884,770,7897,7885,770,7898,416,769,7899,417,769,7900,416,768,7901,417,768,7902,416,777,7903,417,777,7904,416,771,7905,417,771,7906,416,803,7907,417,803,7908,85,803,7909,117,803,7910,85,777,7911,117,777,7912,431,769,7913,432,769,7914,431,768,7915,432,768,7916,431,777,7917,432,777,7918,431,771,7919,432,771,7920,431,803,7921,432,803,7922,89,768,7923,121,768,7924,89,803,7925,121,803,7926,89,777,7927,121,777,7928,89,771,7929,121,771,7936,945,787,7937,945,788,7938,7936,768,7939,7937,768,7940,7936,769,7941,7937,769,7942,7936,834,7943,7937,834,7944,913,787,7945,913,788,7946,7944,768,7947,7945,768,7948,7944,769,7949,7945,769,7950,7944,834,7951,7945,834,7952,949,787,7953,949,788,7954,7952,768,7955,7953,768,7956,7952,769,7957,7953,769,7960,917,787,7961,917,788,7962,7960,768,7963,7961,768,7964,7960,769,7965,7961,769,7968,951,787,7969,951,788,7970,7968,768,7971,7969,768,7972,7968,769,7973,7969,769,7974,7968,834,7975,7969,834,7976,919,787,7977,919,788,7978,7976,768,7979,7977,768,7980,7976,769,7981,7977,769,7982,7976,834,7983,7977,834,7984,953,787,7985,953,788,7986,7984,768,7987,7985,768,7988,7984,769,7989,7985,769,7990,7984,834,7991,7985,834,7992,921,787,7993,921,788,7994,7992,768,7995,7993,768,7996,7992,769,7997,7993,769,7998,7992,834,7999,7993,834,8000,959,787,8001,959,788,8002,8000,768,8003,8001,768,8004,8000,769,8005,8001,769,8008,927,787,8009,927,788,8010,8008,768,8011,8009,768,8012,8008,769,8013,8009,769,8016,965,787,8017,965,788,8018,8016,768,8019,8017,768,8020,8016,769,8021,8017,769,8022,8016,834,8023,8017,834,8025,933,788,8027,8025,768,8029,8025,769,8031,8025,834,8032,969,787,8033,969,788,8034,8032,768,8035,8033,768,8036,8032,769,8037,8033,769,8038,8032,834,8039,8033,834,8040,937,787,8041,937,788,8042,8040,768,8043,8041,768,8044,8040,769,8045,8041,769,8046,8040,834,8047,8041,834,8048,945,768,8049,940,0,8050,949,768,8051,941,0,8052,951,768,8053,942,0,8054,953,768,8055,943,0,8056,959,768,8057,972,0,8058,965,768,8059,973,0,8060,969,768,8061,974,0,8064,7936,837,8065,7937,837,8066,7938,837,8067,7939,837,8068,7940,837,8069,7941,837,8070,7942,837,8071,7943,837,8072,7944,837,8073,7945,837,8074,7946,837,8075,7947,837,8076,7948,837,8077,7949,837,8078,7950,837,8079,7951,837,8080,7968,837,8081,7969,837,8082,7970,837,8083,7971,837,8084,7972,837,8085,7973,837,8086,7974,837,8087,7975,837,8088,7976,837,8089,7977,837,8090,7978,837,8091,7979,837,8092,7980,837,8093,7981,837,8094,7982,837,8095,7983,837,8096,8032,837,8097,8033,837,8098,8034,837,8099,8035,837,8100,8036,837,8101,8037,837,8102,8038,837,8103,8039,837,8104,8040,837,8105,8041,837,8106,8042,837,8107,8043,837,8108,8044,837,8109,8045,837,8110,8046,837,8111,8047,837,8112,945,774,8113,945,772,8114,8048,837,8115,945,837,8116,940,837,8118,945,834,8119,8118,837,8120,913,774,8121,913,772,8122,913,768,8123,902,0,8124,913,837,8126,953,0,8129,168,834,8130,8052,837,8131,951,837,8132,942,837,8134,951,834,8135,8134,837,8136,917,768,8137,904,0,8138,919,768,8139,905,0,8140,919,837,8141,8127,768,8142,8127,769,8143,8127,834,8144,953,774,8145,953,772,8146,970,768,8147,912,0,8150,953,834,8151,970,834,8152,921,774,8153,921,772,8154,921,768,8155,906,0,8157,8190,768,8158,8190,769,8159,8190,834,8160,965,774,8161,965,772,8162,971,768,8163,944,0,8164,961,787,8165,961,788,8166,965,834,8167,971,834,8168,933,774,8169,933,772,8170,933,768,8171,910,0,8172,929,788,8173,168,768,8174,901,0,8175,96,0,8178,8060,837,8179,969,837,8180,974,837,8182,969,834,8183,8182,837,8184,927,768,8185,908,0,8186,937,768,8187,911,0,8188,937,837,8189,180,0,8192,8194,0,8193,8195,0,8486,937,0,8490,75,0,8491,197,0,8602,8592,824,8603,8594,824,8622,8596,824,8653,8656,824,8654,8660,824,8655,8658,824,8708,8707,824,8713,8712,824,8716,8715,824,8740,8739,824,8742,8741,824,8769,8764,824,8772,8771,824,8775,8773,824,8777,8776,824,8800,61,824,8802,8801,824,8813,8781,824,8814,60,824,8815,62,824,8816,8804,824,8817,8805,824,8820,8818,824,8821,8819,824,8824,8822,824,8825,8823,824,8832,8826,824,8833,8827,824,8836,8834,824,8837,8835,824,8840,8838,824,8841,8839,824,8876,8866,824,8877,8872,824,8878,8873,824,8879,8875,824,8928,8828,824,8929,8829,824,8930,8849,824,8931,8850,824,8938,8882,824,8939,8883,824,8940,8884,824,8941,8885,824,9001,12296,0,9002,12297,0,10972,10973,824,12364,12363,12441,12366,12365,12441,12368,12367,12441,12370,12369,12441,12372,12371,12441,12374,12373,12441,12376,12375,12441,12378,12377,12441,12380,12379,12441,12382,12381,12441,12384,12383,12441,12386,12385,12441,12389,12388,12441,12391,12390,12441,12393,12392,12441,12400,12399,12441,12401,12399,12442,12403,12402,12441,12404,12402,12442,12406,12405,12441,12407,12405,12442,12409,12408,12441,12410,12408,12442,12412,12411,12441,12413,12411,12442,12436,12358,12441,12446,12445,12441,12460,12459,12441,12462,12461,12441,12464,12463,12441,12466,12465,12441,12468,12467,12441,12470,12469,12441,12472,12471,12441,12474,12473,12441,12476,12475,12441,12478,12477,12441,12480,12479,12441,12482,12481,12441,12485,12484,12441,12487,12486,12441,12489,12488,12441,12496,12495,12441,12497,12495,12442,12499,12498,12441,12500,12498,12442,12502,12501,12441,12503,12501,12442,12505,12504,12441,12506,12504,12442,12508,12507,12441,12509,12507,12442,12532,12454,12441,12535,12527,12441,12536,12528,12441,12537,12529,12441,12538,12530,12441,12542,12541,12441,63744,35912,0,63745,26356,0,63746,36554,0,63747,36040,0,63748,28369,0,63749,20018,0,63750,21477,0,63751,40860,0,63752,40860,0,63753,22865,0,63754,37329,0,63755,21895,0,63756,22856,0,63757,25078,0,63758,30313,0,63759,32645,0,63760,34367,0,63761,34746,0,63762,35064,0,63763,37007,0,63764,27138,0,63765,27931,0,63766,28889,0,63767,29662,0,63768,33853,0,63769,37226,0,63770,39409,0,63771,20098,0,63772,21365,0,63773,27396,0,63774,29211,0,63775,34349,0,63776,40478,0,63777,23888,0,63778,28651,0,63779,34253,0,63780,35172,0,63781,25289,0,63782,33240,0,63783,34847,0,63784,24266,0,63785,26391,0,63786,28010,0,63787,29436,0,63788,37070,0,63789,20358,0,63790,20919,0,63791,21214,0,63792,25796,0,63793,27347,0,63794,29200,0,63795,30439,0,63796,32769,0,63797,34310,0,63798,34396,0,63799,36335,0,63800,38706,0,63801,39791,0,63802,40442,0,63803,30860,0,63804,31103,0,63805,32160,0,63806,33737,0,63807,37636,0,63808,40575,0,63809,35542,0,63810,22751,0,63811,24324,0,63812,31840,0,63813,32894,0,63814,29282,0,63815,30922,0,63816,36034,0,63817,38647,0,63818,22744,0,63819,23650,0,63820,27155,0,63821,28122,0,63822,28431,0,63823,32047,0,63824,32311,0,63825,38475,0,63826,21202,0,63827,32907,0,63828,20956,0,63829,20940,0,63830,31260,0,63831,32190,0,63832,33777,0,63833,38517,0,63834,35712,0,63835,25295,0,63836,27138,0,63837,35582,0,63838,20025,0,63839,23527,0,63840,24594,0,63841,29575,0,63842,30064,0,63843,21271,0,63844,30971,0,63845,20415,0,63846,24489,0,63847,19981,0,63848,27852,0,63849,25976,0,63850,32034,0,63851,21443,0,63852,22622,0,63853,30465,0,63854,33865,0,63855,35498,0,63856,27578,0,63857,36784,0,63858,27784,0,63859,25342,0,63860,33509,0,63861,25504,0,63862,30053,0,63863,20142,0,63864,20841,0,63865,20937,0,63866,26753,0,63867,31975,0,63868,33391,0,63869,35538,0,63870,37327,0,63871,21237,0,63872,21570,0,63873,22899,0,63874,24300,0,63875,26053,0,63876,28670,0,63877,31018,0,63878,38317,0,63879,39530,0,63880,40599,0,63881,40654,0,63882,21147,0,63883,26310,0,63884,27511,0,63885,36706,0,63886,24180,0,63887,24976,0,63888,25088,0,63889,25754,0,63890,28451,0,63891,29001,0,63892,29833,0,63893,31178,0,63894,32244,0,63895,32879,0,63896,36646,0,63897,34030,0,63898,36899,0,63899,37706,0,63900,21015,0,63901,21155,0,63902,21693,0,63903,28872,0,63904,35010,0,63905,35498,0,63906,24265,0,63907,24565,0,63908,25467,0,63909,27566,0,63910,31806,0,63911,29557,0,63912,20196,0,63913,22265,0,63914,23527,0,63915,23994,0,63916,24604,0,63917,29618,0,63918,29801,0,63919,32666,0,63920,32838,0,63921,37428,0,63922,38646,0,63923,38728,0,63924,38936,0,63925,20363,0,63926,31150,0,63927,37300,0,63928,38584,0,63929,24801,0,63930,20102,0,63931,20698,0,63932,23534,0,63933,23615,0,63934,26009,0,63935,27138,0,63936,29134,0,63937,30274,0,63938,34044,0,63939,36988,0,63940,40845,0,63941,26248,0,63942,38446,0,63943,21129,0,63944,26491,0,63945,26611,0,63946,27969,0,63947,28316,0,63948,29705,0,63949,30041,0,63950,30827,0,63951,32016,0,63952,39006,0,63953,20845,0,63954,25134,0,63955,38520,0,63956,20523,0,63957,23833,0,63958,28138,0,63959,36650,0,63960,24459,0,63961,24900,0,63962,26647,0,63963,29575,0,63964,38534,0,63965,21033,0,63966,21519,0,63967,23653,0,63968,26131,0,63969,26446,0,63970,26792,0,63971,27877,0,63972,29702,0,63973,30178,0,63974,32633,0,63975,35023,0,63976,35041,0,63977,37324,0,63978,38626,0,63979,21311,0,63980,28346,0,63981,21533,0,63982,29136,0,63983,29848,0,63984,34298,0,63985,38563,0,63986,40023,0,63987,40607,0,63988,26519,0,63989,28107,0,63990,33256,0,63991,31435,0,63992,31520,0,63993,31890,0,63994,29376,0,63995,28825,0,63996,35672,0,63997,20160,0,63998,33590,0,63999,21050,0,64e3,20999,0,64001,24230,0,64002,25299,0,64003,31958,0,64004,23429,0,64005,27934,0,64006,26292,0,64007,36667,0,64008,34892,0,64009,38477,0,64010,35211,0,64011,24275,0,64012,20800,0,64013,21952,0,64016,22618,0,64018,26228,0,64021,20958,0,64022,29482,0,64023,30410,0,64024,31036,0,64025,31070,0,64026,31077,0,64027,31119,0,64028,38742,0,64029,31934,0,64030,32701,0,64032,34322,0,64034,35576,0,64037,36920,0,64038,37117,0,64042,39151,0,64043,39164,0,64044,39208,0,64045,40372,0,64046,37086,0,64047,38583,0,64048,20398,0,64049,20711,0,64050,20813,0,64051,21193,0,64052,21220,0,64053,21329,0,64054,21917,0,64055,22022,0,64056,22120,0,64057,22592,0,64058,22696,0,64059,23652,0,64060,23662,0,64061,24724,0,64062,24936,0,64063,24974,0,64064,25074,0,64065,25935,0,64066,26082,0,64067,26257,0,64068,26757,0,64069,28023,0,64070,28186,0,64071,28450,0,64072,29038,0,64073,29227,0,64074,29730,0,64075,30865,0,64076,31038,0,64077,31049,0,64078,31048,0,64079,31056,0,64080,31062,0,64081,31069,0,64082,31117,0,64083,31118,0,64084,31296,0,64085,31361,0,64086,31680,0,64087,32244,0,64088,32265,0,64089,32321,0,64090,32626,0,64091,32773,0,64092,33261,0,64093,33401,0,64094,33401,0,64095,33879,0,64096,35088,0,64097,35222,0,64098,35585,0,64099,35641,0,64100,36051,0,64101,36104,0,64102,36790,0,64103,36920,0,64104,38627,0,64105,38911,0,64106,38971,0,64107,24693,0,64108,148206,0,64109,33304,0,64112,20006,0,64113,20917,0,64114,20840,0,64115,20352,0,64116,20805,0,64117,20864,0,64118,21191,0,64119,21242,0,64120,21917,0,64121,21845,0,64122,21913,0,64123,21986,0,64124,22618,0,64125,22707,0,64126,22852,0,64127,22868,0,64128,23138,0,64129,23336,0,64130,24274,0,64131,24281,0,64132,24425,0,64133,24493,0,64134,24792,0,64135,24910,0,64136,24840,0,64137,24974,0,64138,24928,0,64139,25074,0,64140,25140,0,64141,25540,0,64142,25628,0,64143,25682,0,64144,25942,0,64145,26228,0,64146,26391,0,64147,26395,0,64148,26454,0,64149,27513,0,64150,27578,0,64151,27969,0,64152,28379,0,64153,28363,0,64154,28450,0,64155,28702,0,64156,29038,0,64157,30631,0,64158,29237,0,64159,29359,0,64160,29482,0,64161,29809,0,64162,29958,0,64163,30011,0,64164,30237,0,64165,30239,0,64166,30410,0,64167,30427,0,64168,30452,0,64169,30538,0,64170,30528,0,64171,30924,0,64172,31409,0,64173,31680,0,64174,31867,0,64175,32091,0,64176,32244,0,64177,32574,0,64178,32773,0,64179,33618,0,64180,33775,0,64181,34681,0,64182,35137,0,64183,35206,0,64184,35222,0,64185,35519,0,64186,35576,0,64187,35531,0,64188,35585,0,64189,35582,0,64190,35565,0,64191,35641,0,64192,35722,0,64193,36104,0,64194,36664,0,64195,36978,0,64196,37273,0,64197,37494,0,64198,38524,0,64199,38627,0,64200,38742,0,64201,38875,0,64202,38911,0,64203,38923,0,64204,38971,0,64205,39698,0,64206,40860,0,64207,141386,0,64208,141380,0,64209,144341,0,64210,15261,0,64211,16408,0,64212,16441,0,64213,152137,0,64214,154832,0,64215,163539,0,64216,40771,0,64217,40846,0,64285,1497,1460,64287,1522,1463,64298,1513,1473,64299,1513,1474,64300,64329,1473,64301,64329,1474,64302,1488,1463,64303,1488,1464,64304,1488,1468,64305,1489,1468,64306,1490,1468,64307,1491,1468,64308,1492,1468,64309,1493,1468,64310,1494,1468,64312,1496,1468,64313,1497,1468,64314,1498,1468,64315,1499,1468,64316,1500,1468,64318,1502,1468,64320,1504,1468,64321,1505,1468,64323,1507,1468,64324,1508,1468,64326,1510,1468,64327,1511,1468,64328,1512,1468,64329,1513,1468,64330,1514,1468,64331,1493,1465,64332,1489,1471,64333,1499,1471,64334,1508,1471,67017,67026,775,67044,67034,775,69786,69785,69818,69788,69787,69818,69803,69797,69818,69934,69937,69927,69935,69938,69927,70475,70471,70462,70476,70471,70487,70531,70530,70601,70533,70532,70587,70542,70539,70594,70545,70544,70601,70597,70594,70594,70599,70594,70584,70600,70594,70601,70843,70841,70842,70844,70841,70832,70846,70841,70845,71098,71096,71087,71099,71097,71087,71992,71989,71984,90401,90398,90398,90402,90398,90409,90403,90398,90399,90404,90409,90399,90405,90398,90400,90406,90401,90399,90407,90402,90399,90408,90401,90400,93544,93543,93543,93545,93539,93543,93546,93545,93543,119134,119127,119141,119135,119128,119141,119136,119135,119150,119137,119135,119151,119138,119135,119152,119139,119135,119153,119140,119135,119154,119227,119225,119141,119228,119226,119141,119229,119227,119150,119230,119228,119150,119231,119227,119151,119232,119228,119151,194560,20029,0,194561,20024,0,194562,20033,0,194563,131362,0,194564,20320,0,194565,20398,0,194566,20411,0,194567,20482,0,194568,20602,0,194569,20633,0,194570,20711,0,194571,20687,0,194572,13470,0,194573,132666,0,194574,20813,0,194575,20820,0,194576,20836,0,194577,20855,0,194578,132380,0,194579,13497,0,194580,20839,0,194581,20877,0,194582,132427,0,194583,20887,0,194584,20900,0,194585,20172,0,194586,20908,0,194587,20917,0,194588,168415,0,194589,20981,0,194590,20995,0,194591,13535,0,194592,21051,0,194593,21062,0,194594,21106,0,194595,21111,0,194596,13589,0,194597,21191,0,194598,21193,0,194599,21220,0,194600,21242,0,194601,21253,0,194602,21254,0,194603,21271,0,194604,21321,0,194605,21329,0,194606,21338,0,194607,21363,0,194608,21373,0,194609,21375,0,194610,21375,0,194611,21375,0,194612,133676,0,194613,28784,0,194614,21450,0,194615,21471,0,194616,133987,0,194617,21483,0,194618,21489,0,194619,21510,0,194620,21662,0,194621,21560,0,194622,21576,0,194623,21608,0,194624,21666,0,194625,21750,0,194626,21776,0,194627,21843,0,194628,21859,0,194629,21892,0,194630,21892,0,194631,21913,0,194632,21931,0,194633,21939,0,194634,21954,0,194635,22294,0,194636,22022,0,194637,22295,0,194638,22097,0,194639,22132,0,194640,20999,0,194641,22766,0,194642,22478,0,194643,22516,0,194644,22541,0,194645,22411,0,194646,22578,0,194647,22577,0,194648,22700,0,194649,136420,0,194650,22770,0,194651,22775,0,194652,22790,0,194653,22810,0,194654,22818,0,194655,22882,0,194656,136872,0,194657,136938,0,194658,23020,0,194659,23067,0,194660,23079,0,194661,23e3,0,194662,23142,0,194663,14062,0,194664,14076,0,194665,23304,0,194666,23358,0,194667,23358,0,194668,137672,0,194669,23491,0,194670,23512,0,194671,23527,0,194672,23539,0,194673,138008,0,194674,23551,0,194675,23558,0,194676,24403,0,194677,23586,0,194678,14209,0,194679,23648,0,194680,23662,0,194681,23744,0,194682,23693,0,194683,138724,0,194684,23875,0,194685,138726,0,194686,23918,0,194687,23915,0,194688,23932,0,194689,24033,0,194690,24034,0,194691,14383,0,194692,24061,0,194693,24104,0,194694,24125,0,194695,24169,0,194696,14434,0,194697,139651,0,194698,14460,0,194699,24240,0,194700,24243,0,194701,24246,0,194702,24266,0,194703,172946,0,194704,24318,0,194705,140081,0,194706,140081,0,194707,33281,0,194708,24354,0,194709,24354,0,194710,14535,0,194711,144056,0,194712,156122,0,194713,24418,0,194714,24427,0,194715,14563,0,194716,24474,0,194717,24525,0,194718,24535,0,194719,24569,0,194720,24705,0,194721,14650,0,194722,14620,0,194723,24724,0,194724,141012,0,194725,24775,0,194726,24904,0,194727,24908,0,194728,24910,0,194729,24908,0,194730,24954,0,194731,24974,0,194732,25010,0,194733,24996,0,194734,25007,0,194735,25054,0,194736,25074,0,194737,25078,0,194738,25104,0,194739,25115,0,194740,25181,0,194741,25265,0,194742,25300,0,194743,25424,0,194744,142092,0,194745,25405,0,194746,25340,0,194747,25448,0,194748,25475,0,194749,25572,0,194750,142321,0,194751,25634,0,194752,25541,0,194753,25513,0,194754,14894,0,194755,25705,0,194756,25726,0,194757,25757,0,194758,25719,0,194759,14956,0,194760,25935,0,194761,25964,0,194762,143370,0,194763,26083,0,194764,26360,0,194765,26185,0,194766,15129,0,194767,26257,0,194768,15112,0,194769,15076,0,194770,20882,0,194771,20885,0,194772,26368,0,194773,26268,0,194774,32941,0,194775,17369,0,194776,26391,0,194777,26395,0,194778,26401,0,194779,26462,0,194780,26451,0,194781,144323,0,194782,15177,0,194783,26618,0,194784,26501,0,194785,26706,0,194786,26757,0,194787,144493,0,194788,26766,0,194789,26655,0,194790,26900,0,194791,15261,0,194792,26946,0,194793,27043,0,194794,27114,0,194795,27304,0,194796,145059,0,194797,27355,0,194798,15384,0,194799,27425,0,194800,145575,0,194801,27476,0,194802,15438,0,194803,27506,0,194804,27551,0,194805,27578,0,194806,27579,0,194807,146061,0,194808,138507,0,194809,146170,0,194810,27726,0,194811,146620,0,194812,27839,0,194813,27853,0,194814,27751,0,194815,27926,0,194816,27966,0,194817,28023,0,194818,27969,0,194819,28009,0,194820,28024,0,194821,28037,0,194822,146718,0,194823,27956,0,194824,28207,0,194825,28270,0,194826,15667,0,194827,28363,0,194828,28359,0,194829,147153,0,194830,28153,0,194831,28526,0,194832,147294,0,194833,147342,0,194834,28614,0,194835,28729,0,194836,28702,0,194837,28699,0,194838,15766,0,194839,28746,0,194840,28797,0,194841,28791,0,194842,28845,0,194843,132389,0,194844,28997,0,194845,148067,0,194846,29084,0,194847,148395,0,194848,29224,0,194849,29237,0,194850,29264,0,194851,149e3,0,194852,29312,0,194853,29333,0,194854,149301,0,194855,149524,0,194856,29562,0,194857,29579,0,194858,16044,0,194859,29605,0,194860,16056,0,194861,16056,0,194862,29767,0,194863,29788,0,194864,29809,0,194865,29829,0,194866,29898,0,194867,16155,0,194868,29988,0,194869,150582,0,194870,30014,0,194871,150674,0,194872,30064,0,194873,139679,0,194874,30224,0,194875,151457,0,194876,151480,0,194877,151620,0,194878,16380,0,194879,16392,0,194880,30452,0,194881,151795,0,194882,151794,0,194883,151833,0,194884,151859,0,194885,30494,0,194886,30495,0,194887,30495,0,194888,30538,0,194889,16441,0,194890,30603,0,194891,16454,0,194892,16534,0,194893,152605,0,194894,30798,0,194895,30860,0,194896,30924,0,194897,16611,0,194898,153126,0,194899,31062,0,194900,153242,0,194901,153285,0,194902,31119,0,194903,31211,0,194904,16687,0,194905,31296,0,194906,31306,0,194907,31311,0,194908,153980,0,194909,154279,0,194910,154279,0,194911,31470,0,194912,16898,0,194913,154539,0,194914,31686,0,194915,31689,0,194916,16935,0,194917,154752,0,194918,31954,0,194919,17056,0,194920,31976,0,194921,31971,0,194922,32e3,0,194923,155526,0,194924,32099,0,194925,17153,0,194926,32199,0,194927,32258,0,194928,32325,0,194929,17204,0,194930,156200,0,194931,156231,0,194932,17241,0,194933,156377,0,194934,32634,0,194935,156478,0,194936,32661,0,194937,32762,0,194938,32773,0,194939,156890,0,194940,156963,0,194941,32864,0,194942,157096,0,194943,32880,0,194944,144223,0,194945,17365,0,194946,32946,0,194947,33027,0,194948,17419,0,194949,33086,0,194950,23221,0,194951,157607,0,194952,157621,0,194953,144275,0,194954,144284,0,194955,33281,0,194956,33284,0,194957,36766,0,194958,17515,0,194959,33425,0,194960,33419,0,194961,33437,0,194962,21171,0,194963,33457,0,194964,33459,0,194965,33469,0,194966,33510,0,194967,158524,0,194968,33509,0,194969,33565,0,194970,33635,0,194971,33709,0,194972,33571,0,194973,33725,0,194974,33767,0,194975,33879,0,194976,33619,0,194977,33738,0,194978,33740,0,194979,33756,0,194980,158774,0,194981,159083,0,194982,158933,0,194983,17707,0,194984,34033,0,194985,34035,0,194986,34070,0,194987,160714,0,194988,34148,0,194989,159532,0,194990,17757,0,194991,17761,0,194992,159665,0,194993,159954,0,194994,17771,0,194995,34384,0,194996,34396,0,194997,34407,0,194998,34409,0,194999,34473,0,195e3,34440,0,195001,34574,0,195002,34530,0,195003,34681,0,195004,34600,0,195005,34667,0,195006,34694,0,195007,17879,0,195008,34785,0,195009,34817,0,195010,17913,0,195011,34912,0,195012,34915,0,195013,161383,0,195014,35031,0,195015,35038,0,195016,17973,0,195017,35066,0,195018,13499,0,195019,161966,0,195020,162150,0,195021,18110,0,195022,18119,0,195023,35488,0,195024,35565,0,195025,35722,0,195026,35925,0,195027,162984,0,195028,36011,0,195029,36033,0,195030,36123,0,195031,36215,0,195032,163631,0,195033,133124,0,195034,36299,0,195035,36284,0,195036,36336,0,195037,133342,0,195038,36564,0,195039,36664,0,195040,165330,0,195041,165357,0,195042,37012,0,195043,37105,0,195044,37137,0,195045,165678,0,195046,37147,0,195047,37432,0,195048,37591,0,195049,37592,0,195050,37500,0,195051,37881,0,195052,37909,0,195053,166906,0,195054,38283,0,195055,18837,0,195056,38327,0,195057,167287,0,195058,18918,0,195059,38595,0,195060,23986,0,195061,38691,0,195062,168261,0,195063,168474,0,195064,19054,0,195065,19062,0,195066,38880,0,195067,168970,0,195068,19122,0,195069,169110,0,195070,38923,0,195071,38923,0,195072,38953,0,195073,169398,0,195074,39138,0,195075,19251,0,195076,39209,0,195077,39335,0,195078,39362,0,195079,39422,0,195080,19406,0,195081,170800,0,195082,39698,0,195083,4e4,0,195084,40189,0,195085,19662,0,195086,19693,0,195087,40295,0,195088,172238,0,195089,19704,0,195090,172293,0,195091,172558,0,195092,172689,0,195093,40635,0,195094,19798,0,195095,40697,0,195096,40702,0,195097,40709,0,195098,40719,0,195099,40726,0,195100,40763,0,195101,173568,0],t.t)
B.aP=s(["isol","fina","fin2","fin3","medi","med2","init"],t.s)
B.bh=new A.d9(1,"children")
B.bi=new A.d9(2,"leaves")
B.cc=s([B.aH,B.bh,B.bi],A.aF("n<d9>"))
B.D=s(["Zzzz","Zyyy","Zinh","Latn","Grek","Cyrl","Armn","Hebr","Arab","Syrc","Thaa","Deva","Beng","Guru","Gujr","Orya","Taml","Telu","Knda","Mlym","Sinh","Thai","Laoo","Tibt","Mymr","Geor","Hang","Ethi","Cher","Cans","Ogam","Runr","Khmr","Mong","Hira","Kana","Bopo","Hani","Yiii","Ital","Goth","Dsrt","Tglg","Hano","Buhd","Tagb","Limb","Tale","Linb","Ugar","Shaw","Osma","Cprt","Brai","Bugi","Copt","Talu","Glag","Tfng","Sylo","Xpeo","Khar","Bali","Xsux","Phnx","Phag","Nkoo","Sund","Lepc","Olck","Vaii","Saur","Kali","Rjng","Lyci","Cari","Lydi","Cham","Lana","Tavt","Avst","Egyp","Samr","Lisu","Bamu","Java","Mtei","Armi","Sarb","Prti","Phli","Orkh","Kthi","Batk","Brah","Mand","Cakm","Merc","Mero","Plrd","Shrd","Sora","Takr","Aghb","Bass","Dupl","Elba","Gran","Hmng","Khoj","Lina","Mahj","Mani","Mend","Modi","Mroo","Narb","Nbat","Palm","Pauc","Perm","Phlp","Sidd","Sind","Tirh","Wara","Ahom","Hluw","Hatr","Mult","Hung","Sgnw","Adlm","Bhks","Marc","Newa","Osge","Tang","Gonm","Nshu","Soyo","Zanb","Dogr","Gong","Maka","Medf","Rohg","Sogd","Sogo","Elym","Nand","Hmnp","Wcho","Chrs","Diak","Kits","Yezi","Cpmn","Ougr","Tnsa","Toto","Vith","Kawi","Nagm","Gara","Gukh","Krai","Onao","Sunu","Todr","Tutg","Sidt","Tayo","Tols","Berf"],t.s)
B.dM=new A.f(1536,1540)
B.dN=new A.f(1542,1547)
B.dO=new A.f(1549,1562)
B.dP=new A.f(1564,1566)
B.dQ=new A.f(1568,1599)
B.dR=new A.f(1601,1610)
B.dS=new A.f(1622,1647)
B.dT=new A.f(1649,1756)
B.dU=new A.f(1758,1805)
B.dV=new A.f(1807,1866)
B.dW=new A.f(1869,1919)
B.dX=new A.f(1984,2042)
B.dY=new A.f(2045,2047)
B.dZ=new A.f(2112,2139)
B.e_=new A.f(2142,2142)
B.e0=new A.f(2144,2154)
B.e1=new A.f(2160,2193)
B.e2=new A.f(2199,2273)
B.e3=new A.f(2275,2303)
B.ea=new A.f(6144,6145)
B.eb=new A.f(6148,6148)
B.ec=new A.f(6150,6169)
B.ed=new A.f(6176,6264)
B.ee=new A.f(6272,6314)
B.e7=new A.f(43072,43127)
B.ef=new A.f(64336,64829)
B.eg=new A.f(64832,64975)
B.ei=new A.f(65008,65023)
B.ej=new A.f(65136,65140)
B.ek=new A.f(65142,65276)
B.el=new A.f(68288,68326)
B.em=new A.f(68331,68342)
B.en=new A.f(68480,68497)
B.eo=new A.f(68505,68508)
B.ep=new A.f(68521,68527)
B.eq=new A.f(68864,68903)
B.er=new A.f(68912,68921)
B.es=new A.f(69216,69246)
B.et=new A.f(69314,69319)
B.eu=new A.f(69328,69336)
B.ev=new A.f(69370,69375)
B.ew=new A.f(69424,69465)
B.ex=new A.f(69488,69513)
B.ey=new A.f(69552,69579)
B.ez=new A.f(71264,71276)
B.d3=new A.f(113664,113770)
B.d4=new A.f(113776,113788)
B.d5=new A.f(113792,113800)
B.d6=new A.f(113808,113817)
B.d7=new A.f(113820,113823)
B.d9=new A.f(125184,125259)
B.da=new A.f(125264,125273)
B.db=new A.f(125278,125279)
B.dc=new A.f(126464,126467)
B.dd=new A.f(126469,126495)
B.de=new A.f(126497,126498)
B.df=new A.f(126500,126500)
B.dg=new A.f(126503,126503)
B.dh=new A.f(126505,126514)
B.di=new A.f(126516,126519)
B.dj=new A.f(126521,126521)
B.dk=new A.f(126523,126523)
B.dl=new A.f(126530,126530)
B.dm=new A.f(126535,126535)
B.dn=new A.f(126537,126537)
B.dp=new A.f(126539,126539)
B.dq=new A.f(126541,126543)
B.dr=new A.f(126545,126546)
B.ds=new A.f(126548,126548)
B.dt=new A.f(126551,126551)
B.du=new A.f(126553,126553)
B.dv=new A.f(126555,126555)
B.dw=new A.f(126557,126557)
B.dx=new A.f(126559,126559)
B.dy=new A.f(126561,126562)
B.dz=new A.f(126564,126564)
B.dA=new A.f(126567,126570)
B.dB=new A.f(126572,126578)
B.dC=new A.f(126580,126583)
B.dD=new A.f(126585,126588)
B.dE=new A.f(126590,126590)
B.dF=new A.f(126592,126601)
B.dG=new A.f(126603,126619)
B.dH=new A.f(126625,126627)
B.dI=new A.f(126629,126633)
B.dJ=new A.f(126635,126651)
B.dK=new A.f(126704,126705)
B.aQ=s([B.dM,B.dN,B.dO,B.dP,B.dQ,B.dR,B.dS,B.dT,B.dU,B.dV,B.dW,B.dX,B.dY,B.dZ,B.e_,B.e0,B.e1,B.e2,B.e3,B.ea,B.eb,B.ec,B.ed,B.ee,B.e7,B.ef,B.eg,B.ei,B.ej,B.ek,B.el,B.em,B.en,B.eo,B.ep,B.eq,B.er,B.es,B.et,B.eu,B.ev,B.ew,B.ex,B.ey,B.ez,B.d3,B.d4,B.d5,B.d6,B.d7,B.d9,B.da,B.db,B.dc,B.dd,B.de,B.df,B.dg,B.dh,B.di,B.dj,B.dk,B.dl,B.dm,B.dn,B.dp,B.dq,B.dr,B.ds,B.dt,B.du,B.dv,B.dw,B.dx,B.dy,B.dz,B.dA,B.dB,B.dC,B.dD,B.dE,B.dF,B.dG,B.dH,B.dI,B.dJ,B.dK],t.A)
B.ce=s(["text-color","text-opacity","text-halo-color","text-halo-width","text-halo-blur","icon-color","icon-opacity","icon-halo-color","icon-halo-width","icon-halo-blur"],t.s)
B.cf=s(["a","b","c"],t.s)
B.cg=s(["bng2","beng"],t.s)
B.ch=s(["dev2","deva"],t.s)
B.af=new A.bi(0,"round")
B.ag=new A.bi(1,"bevel")
B.a_=new A.bi(2,"miter")
B.ay=new A.bi(3,"none")
B.ah=new A.bi(4,"fakeround")
B.az=new A.bi(5,"flipbevel")
B.ai=new A.bi(6,"butt")
B.aA=new A.bi(7,"square")
B.aR=s([B.af,B.ag,B.a_,B.ay,B.ah,B.az,B.ai,B.aA],A.aF("n<bi>"))
B.aT=s([],t.dY)
B.aS=s([],t.e)
B.aq=s([],t.hD)
B.cl=s([],t.i9)
B.aa=s([],t.r)
B.ar=s([],t.w)
B.co=s([],t.jn)
B.ci=s([],t.x)
B.a7=s([],t.s)
B.ck=s([],t.aq)
B.aU=s([],t.U)
B.cm=s([],t.l)
B.cp=s([],t.cF)
B.P=s([],t.t)
B.a8=s([],t.dM)
B.a9=s([],t.bU)
B.cn=s([],t.oZ)
B.d8=new A.f(11,1)
B.dL=new A.f(12,0)
B.cq=s([B.d8,B.dL],t.I)
B.cr=s([!1,!0],t.u)
B.cs=s(["gjr2","gujr"],t.s)
B.ct=s(["gur2","guru"],t.s)
B.ad=new A.bU(0,"whole")
B.ae=new A.bU(1,"ground")
B.b5=new A.bU(2,"buildings")
B.b6=new A.bU(3,"labels")
B.aV=s([B.ad,B.ae,B.b5,B.b6],A.aF("n<bU>"))
B.cu=s(["kana"],t.s)
B.cv=s(["knd2","knda"],t.s)
B.as=s(["linear"],t.s)
B.cw=s(["fill-outline-color","fill-opacity"],t.s)
B.cx=s(["mlm2","mlym"],t.s)
B.cy=s(["mym2","mymr"],t.s)
B.cz=s(["vai "],t.s)
B.cA=s([null,null,null,null],t.e5)
B.cB=s(["ory2","orya"],t.s)
B.V=s([40,41,0,41,40,1,91,93,0,93,91,1,123,125,0,125,123,1,3898,3899,0,3899,3898,1,3900,3901,0,3901,3900,1,5787,5788,0,5788,5787,1,8261,8262,0,8262,8261,1,8317,8318,0,8318,8317,1,8333,8334,0,8334,8333,1,8968,8969,0,8969,8968,1,8970,8971,0,8971,8970,1,9001,9002,0,9002,9001,1,10088,10089,0,10089,10088,1,10090,10091,0,10091,10090,1,10092,10093,0,10093,10092,1,10094,10095,0,10095,10094,1,10096,10097,0,10097,10096,1,10098,10099,0,10099,10098,1,10100,10101,0,10101,10100,1,10181,10182,0,10182,10181,1,10214,10215,0,10215,10214,1,10216,10217,0,10217,10216,1,10218,10219,0,10219,10218,1,10220,10221,0,10221,10220,1,10222,10223,0,10223,10222,1,10627,10628,0,10628,10627,1,10629,10630,0,10630,10629,1,10631,10632,0,10632,10631,1,10633,10634,0,10634,10633,1,10635,10636,0,10636,10635,1,10637,10640,0,10638,10639,1,10639,10638,0,10640,10637,1,10641,10642,0,10642,10641,1,10643,10644,0,10644,10643,1,10645,10646,0,10646,10645,1,10647,10648,0,10648,10647,1,10712,10713,0,10713,10712,1,10714,10715,0,10715,10714,1,10748,10749,0,10749,10748,1,11810,11811,0,11811,11810,1,11812,11813,0,11813,11812,1,11814,11815,0,11815,11814,1,11816,11817,0,11817,11816,1,11861,11862,0,11862,11861,1,11863,11864,0,11864,11863,1,11865,11866,0,11866,11865,1,11867,11868,0,11868,11867,1,12296,12297,0,12297,12296,1,12298,12299,0,12299,12298,1,12300,12301,0,12301,12300,1,12302,12303,0,12303,12302,1,12304,12305,0,12305,12304,1,12308,12309,0,12309,12308,1,12310,12311,0,12311,12310,1,12312,12313,0,12313,12312,1,12314,12315,0,12315,12314,1,65113,65114,0,65114,65113,1,65115,65116,0,65116,65115,1,65117,65118,0,65118,65117,1,65288,65289,0,65289,65288,1,65339,65341,0,65341,65339,1,65371,65373,0,65373,65371,1,65375,65376,0,65376,65375,1,65378,65379,0,65379,65378,1],t.t)
B.cC=s(["circle-color","circle-opacity","circle-radius","circle-stroke-color","circle-stroke-width","circle-stroke-opacity","circle-blur"],t.s)
B.cD=s(["type","source","source-layer","minzoom","maxzoom","filter","layout"],t.s)
B.cE=s(["yi  "],t.s)
B.J=new A.Q(0,0,0)
B.w=new A.Q(0,1,2)
B.ac=new A.Q(0,1,1)
B.av=new A.Q(0,1,6)
B.c4=s([B.J,B.w,B.ac,B.w,B.ac,B.av],t.Q)
B.eA=new A.Q(0,3,5)
B.c1=s([B.J,B.w,B.ac,B.w,B.eA,B.av],t.Q)
B.eO=new A.Q(7,2,1)
B.eP=new A.Q(7,2,3)
B.eQ=new A.Q(7,2,4)
B.eR=new A.Q(7,2,6)
B.c5=s([B.J,B.w,B.eO,B.eP,B.eQ,B.eR],t.Q)
B.eG=new A.Q(5,2,1)
B.eH=new A.Q(5,2,3)
B.eI=new A.Q(5,2,4)
B.eJ=new A.Q(5,2,6)
B.c7=s([B.J,B.w,B.eG,B.eH,B.eI,B.eJ],t.Q)
B.eK=new A.Q(6,1,1)
B.eL=new A.Q(6,1,2)
B.eN=new A.Q(6,3,5)
B.eM=new A.Q(6,1,6)
B.cd=s([B.J,B.w,B.eK,B.eL,B.eN,B.eM],t.Q)
B.eC=new A.Q(1,1,1)
B.eD=new A.Q(1,1,2)
B.eF=new A.Q(1,3,5)
B.eE=new A.Q(1,1,6)
B.c2=s([B.J,B.w,B.eC,B.eD,B.eF,B.eE],t.Q)
B.eB=new A.Q(0,4,5)
B.c_=s([B.J,B.w,B.ac,B.w,B.eB,B.av],t.Q)
B.aW=s([B.c4,B.c1,B.c5,B.c7,B.cd,B.c2,B.c_],A.aF("n<p<+(d,d,d)>>"))
B.cF=s(["Open Sans Regular","Arial Unicode MS Regular"],t.s)
B.cG=s(["lao "],t.s)
B.W=s([0,8,9,9,9,11,10,10,10,11,11,11,12,12,12,13,13,10,14,27,9,28,30,10,31,31,11,32,32,12,33,34,13,35,37,5,38,42,13,43,43,4,44,44,7,45,45,4,46,47,7,48,57,3,58,58,7,59,64,13,91,96,13,123,126,13,127,132,9,133,133,10,134,159,9,160,160,7,161,161,13,162,165,5,166,169,13,171,172,13,173,173,9,174,175,13,176,177,5,178,179,3,180,180,13,182,184,13,185,185,3,187,191,13,215,215,13,247,247,13,697,698,13,706,719,13,722,735,13,741,749,13,751,767,13,768,879,8,884,885,13,894,894,13,900,901,13,903,903,13,1014,1014,13,1155,1161,8,1418,1418,13,1421,1422,13,1423,1423,5,1424,1424,1,1425,1469,8,1470,1470,1,1471,1471,8,1472,1472,1,1473,1474,8,1475,1475,1,1476,1477,8,1478,1478,1,1479,1479,8,1480,1535,1,1536,1541,6,1542,1543,13,1544,1544,2,1545,1546,5,1547,1547,2,1548,1548,7,1549,1549,2,1550,1551,13,1552,1562,8,1563,1610,2,1611,1631,8,1632,1641,6,1642,1642,5,1643,1644,6,1645,1647,2,1648,1648,8,1649,1749,2,1750,1756,8,1757,1757,6,1758,1758,13,1759,1764,8,1765,1766,2,1767,1768,8,1769,1769,13,1770,1773,8,1774,1775,2,1776,1785,3,1786,1808,2,1809,1809,8,1810,1839,2,1840,1866,8,1867,1957,2,1958,1968,8,1969,1983,2,1984,2026,1,2027,2035,8,2036,2037,1,2038,2041,13,2042,2044,1,2045,2045,8,2046,2069,1,2070,2073,8,2074,2074,1,2075,2083,8,2084,2084,1,2085,2087,8,2088,2088,1,2089,2093,8,2094,2136,1,2137,2139,8,2140,2143,1,2144,2191,2,2192,2193,6,2194,2198,2,2199,2207,8,2208,2249,2,2250,2273,8,2274,2274,6,2275,2306,8,2362,2362,8,2364,2364,8,2369,2376,8,2381,2381,8,2385,2391,8,2402,2403,8,2433,2433,8,2492,2492,8,2497,2500,8,2509,2509,8,2530,2531,8,2546,2547,5,2555,2555,5,2558,2558,8,2561,2562,8,2620,2620,8,2625,2626,8,2631,2632,8,2635,2637,8,2641,2641,8,2672,2673,8,2677,2677,8,2689,2690,8,2748,2748,8,2753,2757,8,2759,2760,8,2765,2765,8,2786,2787,8,2801,2801,5,2810,2815,8,2817,2817,8,2876,2876,8,2879,2879,8,2881,2884,8,2893,2893,8,2901,2902,8,2914,2915,8,2946,2946,8,3008,3008,8,3021,3021,8,3059,3064,13,3065,3065,5,3066,3066,13,3072,3072,8,3076,3076,8,3132,3132,8,3134,3136,8,3142,3144,8,3146,3149,8,3157,3158,8,3170,3171,8,3192,3198,13,3201,3201,8,3260,3260,8,3276,3277,8,3298,3299,8,3328,3329,8,3387,3388,8,3393,3396,8,3405,3405,8,3426,3427,8,3457,3457,8,3530,3530,8,3538,3540,8,3542,3542,8,3633,3633,8,3636,3642,8,3647,3647,5,3655,3662,8,3761,3761,8,3764,3772,8,3784,3790,8,3864,3865,8,3893,3893,8,3895,3895,8,3897,3897,8,3898,3901,13,3953,3966,8,3968,3972,8,3974,3975,8,3981,3991,8,3993,4028,8,4038,4038,8,4141,4144,8,4146,4151,8,4153,4154,8,4157,4158,8,4184,4185,8,4190,4192,8,4209,4212,8,4226,4226,8,4229,4230,8,4237,4237,8,4253,4253,8,4957,4959,8,5008,5017,13,5120,5120,13,5760,5760,12,5787,5788,13,5906,5908,8,5938,5939,8,5970,5971,8,6002,6003,8,6068,6069,8,6071,6077,8,6086,6086,8,6089,6099,8,6107,6107,5,6109,6109,8,6128,6137,13,6144,6154,13,6155,6157,8,6158,6158,9,6159,6159,8,6277,6278,8,6313,6313,8,6432,6434,8,6439,6440,8,6450,6450,8,6457,6459,8,6464,6464,13,6468,6469,13,6622,6655,13,6679,6680,8,6683,6683,8,6742,6742,8,6744,6750,8,6752,6752,8,6754,6754,8,6757,6764,8,6771,6780,8,6783,6783,8,6832,6877,8,6880,6891,8,6912,6915,8,6964,6964,8,6966,6970,8,6972,6972,8,6978,6978,8,7019,7027,8,7040,7041,8,7074,7077,8,7080,7081,8,7083,7085,8,7142,7142,8,7144,7145,8,7149,7149,8,7151,7153,8,7212,7219,8,7222,7223,8,7376,7378,8,7380,7392,8,7394,7400,8,7405,7405,8,7412,7412,8,7416,7417,8,7616,7679,8,8125,8125,13,8127,8129,13,8141,8143,13,8157,8159,13,8173,8175,13,8189,8190,13,8192,8202,12,8203,8205,9,8207,8207,1,8208,8231,13,8232,8232,12,8233,8233,10,8234,8234,14,8235,8235,16,8236,8236,18,8237,8237,15,8238,8238,17,8239,8239,7,8240,8244,5,8245,8259,13,8260,8260,7,8261,8286,13,8287,8287,12,8288,8293,9,8294,8294,19,8295,8295,20,8296,8296,21,8297,8297,22,8298,8303,9,8304,8304,3,8308,8313,3,8314,8315,4,8316,8318,13,8320,8329,3,8330,8331,4,8332,8334,13,8352,8399,5,8400,8432,8,8448,8449,13,8451,8454,13,8456,8457,13,8468,8468,13,8470,8472,13,8478,8483,13,8485,8485,13,8487,8487,13,8489,8489,13,8494,8494,5,8506,8507,13,8512,8516,13,8522,8525,13,8528,8543,13,8585,8587,13,8592,8721,13,8722,8722,4,8723,8723,5,8724,9013,13,9083,9108,13,9110,9257,13,9280,9290,13,9312,9351,13,9352,9371,3,9450,9899,13,9901,10239,13,10496,11123,13,11126,11263,13,11493,11498,13,11503,11505,8,11513,11519,13,11647,11647,8,11744,11775,8,11776,11869,13,11904,11929,13,11931,12019,13,12032,12245,13,12272,12287,13,12288,12288,12,12289,12292,13,12296,12320,13,12330,12333,8,12336,12336,13,12342,12343,13,12349,12351,13,12441,12442,8,12443,12444,13,12448,12448,13,12539,12539,13,12736,12773,13,12783,12783,13,12829,12830,13,12880,12895,13,12924,12926,13,12977,12991,13,13004,13007,13,13175,13178,13,13278,13279,13,13311,13311,13,19904,19967,13,42128,42182,13,42509,42511,13,42607,42610,8,42611,42611,13,42612,42621,8,42622,42623,13,42654,42655,8,42736,42737,8,42752,42785,13,42888,42888,13,43010,43010,8,43014,43014,8,43019,43019,8,43045,43046,8,43048,43051,13,43052,43052,8,43064,43065,5,43124,43127,13,43204,43205,8,43232,43249,8,43263,43263,8,43302,43309,8,43335,43345,8,43392,43394,8,43443,43443,8,43446,43449,8,43452,43453,8,43493,43493,8,43561,43566,8,43569,43570,8,43573,43574,8,43587,43587,8,43596,43596,8,43644,43644,8,43696,43696,8,43698,43700,8,43703,43704,8,43710,43711,8,43713,43713,8,43756,43757,8,43766,43766,8,43882,43883,13,44005,44005,8,44008,44008,8,44013,44013,8,64285,64285,1,64286,64286,8,64287,64296,1,64297,64297,4,64298,64335,1,64336,64450,2,64451,64466,13,64467,64829,2,64830,64847,13,64848,64911,2,64912,64913,13,64914,64967,2,64968,64975,13,64976,65007,9,65008,65020,2,65021,65023,13,65024,65039,8,65040,65049,13,65056,65071,8,65072,65103,13,65104,65104,7,65105,65105,13,65106,65106,7,65108,65108,13,65109,65109,7,65110,65118,13,65119,65119,5,65120,65121,13,65122,65123,4,65124,65126,13,65128,65128,13,65129,65130,5,65131,65131,13,65136,65278,2,65279,65279,9,65281,65282,13,65283,65285,5,65286,65290,13,65291,65291,4,65292,65292,7,65293,65293,4,65294,65295,7,65296,65305,3,65306,65306,7,65307,65312,13,65339,65344,13,65371,65381,13,65504,65505,5,65506,65508,13,65509,65510,5,65512,65518,13,65520,65528,9,65529,65533,13,65534,65535,9,65793,65793,13,65856,65932,13,65936,65948,13,65952,65952,13,66045,66045,8,66272,66272,8,66273,66299,3,66422,66426,8,67584,67870,1,67871,67871,13,67872,68096,1,68097,68099,8,68100,68100,1,68101,68102,8,68103,68107,1,68108,68111,8,68112,68151,1,68152,68154,8,68155,68158,1,68159,68159,8,68160,68324,1,68325,68326,8,68327,68408,1,68409,68415,13,68416,68863,1,68864,68899,2,68900,68903,8,68904,68911,2,68912,68921,6,68922,68927,2,68928,68937,6,68938,68968,1,68969,68973,8,68974,68974,13,68975,69215,1,69216,69246,6,69247,69290,1,69291,69292,8,69293,69311,1,69312,69327,2,69328,69336,13,69337,69369,2,69370,69375,8,69376,69423,1,69424,69445,2,69446,69456,8,69457,69487,2,69488,69505,1,69506,69509,8,69510,69631,1,69633,69633,8,69688,69702,8,69714,69733,13,69744,69744,8,69747,69748,8,69759,69761,8,69811,69814,8,69817,69818,8,69826,69826,8,69888,69890,8,69927,69931,8,69933,69940,8,70003,70003,8,70016,70017,8,70070,70078,8,70089,70092,8,70095,70095,8,70191,70193,8,70196,70196,8,70198,70199,8,70206,70206,8,70209,70209,8,70367,70367,8,70371,70378,8,70400,70401,8,70459,70460,8,70464,70464,8,70502,70508,8,70512,70516,8,70587,70592,8,70606,70606,8,70608,70608,8,70610,70610,8,70625,70626,8,70712,70719,8,70722,70724,8,70726,70726,8,70750,70750,8,70835,70840,8,70842,70842,8,70847,70848,8,70850,70851,8,71090,71093,8,71100,71101,8,71103,71104,8,71132,71133,8,71219,71226,8,71229,71229,8,71231,71232,8,71264,71276,13,71339,71339,8,71341,71341,8,71344,71349,8,71351,71351,8,71453,71453,8,71455,71455,8,71458,71461,8,71463,71467,8,71727,71735,8,71737,71738,8,71995,71996,8,71998,71998,8,72003,72003,8,72148,72151,8,72154,72155,8,72160,72160,8,72193,72198,8,72201,72202,8,72243,72248,8,72251,72254,8,72263,72263,8,72273,72278,8,72281,72283,8,72330,72342,8,72344,72345,8,72544,72544,8,72546,72548,8,72550,72550,8,72752,72758,8,72760,72765,8,72850,72871,8,72874,72880,8,72882,72883,8,72885,72886,8,73009,73014,8,73018,73018,8,73020,73021,8,73023,73029,8,73031,73031,8,73104,73105,8,73109,73109,8,73111,73111,8,73459,73460,8,73472,73473,8,73526,73530,8,73536,73536,8,73538,73538,8,73562,73562,8,73685,73692,13,73693,73696,5,73697,73713,13,78912,78912,8,78919,78933,8,90398,90409,8,90413,90415,8,92912,92916,8,92976,92982,8,94031,94031,8,94095,94098,8,94178,94178,13,94180,94180,8,113821,113822,8,113824,113827,9,117760,117973,13,118e3,118009,3,118010,118012,13,118016,118451,13,118458,118480,13,118496,118512,13,118528,118573,8,118576,118598,8,119143,119145,8,119155,119162,9,119163,119170,8,119173,119179,8,119210,119213,8,119273,119274,13,119296,119361,13,119362,119364,8,119365,119365,13,119552,119638,13,120513,120513,13,120539,120539,13,120571,120571,13,120597,120597,13,120629,120629,13,120655,120655,13,120687,120687,13,120713,120713,13,120745,120745,13,120771,120771,13,120782,120831,3,121344,121398,8,121403,121452,8,121461,121461,8,121476,121476,8,121499,121503,8,121505,121519,8,122880,122886,8,122888,122904,8,122907,122913,8,122915,122916,8,122918,122922,8,123023,123023,8,123184,123190,8,123566,123566,8,123628,123631,8,123647,123647,5,124140,124143,8,124398,124399,8,124643,124643,8,124646,124646,8,124654,124655,8,124661,124661,8,124928,125135,1,125136,125142,8,125143,125251,1,125252,125258,8,125259,126063,1,126064,126143,2,126144,126207,1,126208,126287,2,126288,126463,1,126464,126703,2,126704,126705,13,126706,126719,2,126720,126975,1,126976,127019,13,127024,127123,13,127136,127150,13,127153,127167,13,127169,127183,13,127185,127221,13,127232,127242,3,127243,127247,13,127279,127279,13,127338,127343,13,127405,127405,13,127584,127589,13,127744,128728,13,128732,128748,13,128752,128764,13,128768,128985,13,128992,129003,13,129008,129008,13,129024,129035,13,129040,129095,13,129104,129113,13,129120,129159,13,129168,129197,13,129200,129211,13,129216,129217,13,129232,129240,13,129280,129623,13,129632,129645,13,129648,129660,13,129664,129674,13,129678,129734,13,129736,129736,13,129741,129756,13,129759,129770,13,129775,129784,13,129792,129938,13,129940,130031,13,130032,130041,3,130042,130042,13,131070,131071,9,196606,196607,9,262142,262143,9,327678,327679,9,393214,393215,9,458750,458751,9,524286,524287,9,589822,589823,9,655358,655359,9,720894,720895,9,786430,786431,9,851966,851967,9,917502,917759,9,917760,917999,8,918e3,921599,9,983038,983039,9,1048574,1048575,9,1114110,1114111,9],t.t)
B.v=s([B.h,B.i,B.E,B.m,B.aj,B.a0,B.L,B.ak,B.al,B.A,B.C,B.R,B.S,B.K,B.x,B.y,B.r,B.t,B.z,B.o,B.k,B.l,B.u],t._)
B.cH=s(["tel2","telu"],t.s)
B.cI=s(["tml2","taml"],t.s)
B.aX=s([1569,65152,0,0,0,1570,65153,65154,0,0,1571,65155,65156,0,0,1572,65157,65158,0,0,1573,65159,65160,0,0,1574,65161,65162,65163,65164,1575,65165,65166,0,0,1576,65167,65168,65169,65170,1577,65171,65172,0,0,1578,65173,65174,65175,65176,1579,65177,65178,65179,65180,1580,65181,65182,65183,65184,1581,65185,65186,65187,65188,1582,65189,65190,65191,65192,1583,65193,65194,0,0,1584,65195,65196,0,0,1585,65197,65198,0,0,1586,65199,65200,0,0,1587,65201,65202,65203,65204,1588,65205,65206,65207,65208,1589,65209,65210,65211,65212,1590,65213,65214,65215,65216,1591,65217,65218,65219,65220,1592,65221,65222,65223,65224,1593,65225,65226,65227,65228,1594,65229,65230,65231,65232,1601,65233,65234,65235,65236,1602,65237,65238,65239,65240,1603,65241,65242,65243,65244,1604,65245,65246,65247,65248,1605,65249,65250,65251,65252,1606,65253,65254,65255,65256,1607,65257,65258,65259,65260,1608,65261,65262,0,0,1609,65263,65264,64488,64489,1610,65265,65266,65267,65268,1649,64336,64337,0,0,1655,64477,0,0,0,1657,64358,64359,64360,64361,1658,64350,64351,64352,64353,1659,64338,64339,64340,64341,1662,64342,64343,64344,64345,1663,64354,64355,64356,64357,1664,64346,64347,64348,64349,1667,64374,64375,64376,64377,1668,64370,64371,64372,64373,1670,64378,64379,64380,64381,1671,64382,64383,64384,64385,1672,64392,64393,0,0,1676,64388,64389,0,0,1677,64386,64387,0,0,1678,64390,64391,0,0,1681,64396,64397,0,0,1688,64394,64395,0,0,1700,64362,64363,64364,64365,1702,64366,64367,64368,64369,1705,64398,64399,64400,64401,1709,64467,64468,64469,64470,1711,64402,64403,64404,64405,1713,64410,64411,64412,64413,1715,64406,64407,64408,64409,1722,64414,64415,0,0,1723,64416,64417,64418,64419,1726,64426,64427,64428,64429,1728,64420,64421,0,0,1729,64422,64423,64424,64425,1733,64480,64481,0,0,1734,64473,64474,0,0,1735,64471,64472,0,0,1736,64475,64476,0,0,1737,64482,64483,0,0,1739,64478,64479,0,0,1740,64508,64509,64510,64511,1744,64484,64485,64486,64487,1746,64430,64431,0,0,1747,64432,64433,0,0],t.t)
B.aY=s(["heatmap-density"],t.s)
B.cJ=s(["interpolate",B.as,B.aY,0,"rgba(0, 0, 255, 0)",0.1,"royalblue",0.3,"cyan",0.5,"lime",0.7,"yellow",1,"red"],t.G)
B.cK=s(["nko "],t.s)
B.cW={a:0,c:1,d:2,e:3,g:4,h:5,i:6,j:7,k:8,l:9,n:10,o:11,r:12,s:13,t:14,u:15,w:16,y:17,z:18}
B.cL=new A.ar(B.cW,["\xe0\xe1\xe2\xe3\xe4\xe5\u0101\u0103\u0105","\xe7\u0107\u0109\u010b\u010d","\u010f\u0111","\xe8\xe9\xea\xeb\u0113\u0115\u0117\u0119\u011b","\u011d\u011f\u0121\u0123","\u0125\u0127","\xec\xed\xee\xef\u0129\u012b\u012d\u012f\u0131","\u0135","\u0137","\u013a\u013c\u013e\u0140\u0142","\xf1\u0144\u0146\u0148\u0149","\xf2\xf3\xf4\xf5\xf6\xf8\u014d\u014f\u0151","\u0155\u0157\u0159","\u015b\u015d\u015f\u0161","\u0163\u0165\u0167","\xf9\xfa\xfb\xfc\u0169\u016b\u016d\u016f\u0171\u0173","\u0175","\xfd\xff\u0177","\u017a\u017c\u017e"],t.p1)
B.aZ=new A.bI([32,0,160,0,8192,0.5,8193,1,8194,0.5,8195,1,8196,0.3333333333333333,8197,0.25,8198,0.16666666666666666,8199,-2,8200,-3,8201,0.2,8202,0.0625,8239,-1,8287,0.2222222222222222,12288,1],A.aF("bI<d,c>"))
B.cM=new A.bI([10,22,11,15,12,16,13,17,14,23,15,18,16,19,17,20,18,21,19,14,20,24,21,12,22,25,23,13,24,10,25,11,27,28,28,29,29,30,30,31,31,32,32,33,33,27,84,0,91,0,103,3,130,132,132,131],t.E)
B.ab=new A.bI([33,65045,35,65283,36,65284,37,65285,38,65286,40,65077,41,65078,42,65290,43,65291,44,65040,45,65074,46,12539,47,65295,58,65043,59,65044,60,65087,61,65309,62,65088,63,65046,64,65312,91,65095,92,65340,93,65096,94,65342,95,65075,96,65344,123,65079,124,8213,125,65080,126,65374,162,65504,163,65505,165,65509,166,65508,172,65506,175,65507,8211,65074,8212,65073,8216,65091,8217,65092,8220,65089,8221,65090,8230,65049,8231,12539,8361,65510,12289,65041,12290,65042,12296,65087,12297,65088,12298,65085,12299,65086,12300,65089,12301,65090,12302,65091,12303,65092,12304,65083,12305,65084,12308,65081,12309,65082,12310,65047,12311,65048,65281,65045,65288,65077,65289,65078,65292,65040,65293,65074,65294,12539,65306,65043,65307,65044,65308,65087,65310,65088,65311,65046,65339,65095,65341,65096,65343,65075,65371,65079,65372,8213,65373,65080,65375,65077,65376,65078,65377,65042,65378,65089,65379,65090],t.E)
B.I={}
B.cP=new A.ar(B.I,[],A.aF("ar<o,m?(x)>"))
B.Y=new A.ar(B.I,[],t.p1)
B.f=new A.ar(B.I,[],A.aF("ar<o,m?>"))
B.cN=new A.ar(B.I,[],A.aF("ar<o,+(c,c)>"))
B.b_=new A.ar(B.I,[],A.aF("ar<@,@>"))
B.cO=new A.ar(B.I,[],A.aF("ar<m?,X<o,m?>>"))
B.X=new A.ar(B.I,[],A.aF("ar<m?,m?>"))
B.cY={transparent:0,aliceblue:1,antiquewhite:2,aqua:3,aquamarine:4,azure:5,beige:6,bisque:7,black:8,blanchedalmond:9,blue:10,blueviolet:11,brown:12,burlywood:13,cadetblue:14,chartreuse:15,chocolate:16,coral:17,cornflowerblue:18,cornsilk:19,crimson:20,cyan:21,darkblue:22,darkcyan:23,darkgoldenrod:24,darkgray:25,darkgreen:26,darkgrey:27,darkkhaki:28,darkmagenta:29,darkolivegreen:30,darkorange:31,darkorchid:32,darkred:33,darksalmon:34,darkseagreen:35,darkslateblue:36,darkslategray:37,darkslategrey:38,darkturquoise:39,darkviolet:40,deeppink:41,deepskyblue:42,dimgray:43,dimgrey:44,dodgerblue:45,firebrick:46,floralwhite:47,forestgreen:48,fuchsia:49,gainsboro:50,ghostwhite:51,gold:52,goldenrod:53,gray:54,green:55,greenyellow:56,grey:57,honeydew:58,hotpink:59,indianred:60,indigo:61,ivory:62,khaki:63,lavender:64,lavenderblush:65,lawngreen:66,lemonchiffon:67,lightblue:68,lightcoral:69,lightcyan:70,lightgoldenrodyellow:71,lightgray:72,lightgreen:73,lightgrey:74,lightpink:75,lightsalmon:76,lightseagreen:77,lightskyblue:78,lightslategray:79,lightslategrey:80,lightsteelblue:81,lightyellow:82,lime:83,limegreen:84,linen:85,magenta:86,maroon:87,mediumaquamarine:88,mediumblue:89,mediumorchid:90,mediumpurple:91,mediumseagreen:92,mediumslateblue:93,mediumspringgreen:94,mediumturquoise:95,mediumvioletred:96,midnightblue:97,mintcream:98,mistyrose:99,moccasin:100,navajowhite:101,navy:102,oldlace:103,olive:104,olivedrab:105,orange:106,orangered:107,orchid:108,palegoldenrod:109,palegreen:110,paleturquoise:111,palevioletred:112,papayawhip:113,peachpuff:114,peru:115,pink:116,plum:117,powderblue:118,purple:119,rebeccapurple:120,red:121,rosybrown:122,royalblue:123,saddlebrown:124,salmon:125,sandybrown:126,seagreen:127,seashell:128,sienna:129,silver:130,skyblue:131,slateblue:132,slategray:133,slategrey:134,snow:135,springgreen:136,steelblue:137,tan:138,teal:139,thistle:140,tomato:141,turquoise:142,violet:143,wheat:144,white:145,whitesmoke:146,yellow:147,yellowgreen:148}
B.cQ=new A.ar(B.cY,[0,4293982463,4294634455,4278255615,4286578644,4293984255,4294309340,4294960324,4278190080,4294962125,4278190335,4287245282,4289014314,4292786311,4284456608,4286578432,4291979550,4294934352,4284782061,4294965468,4292613180,4278255615,4278190219,4278225803,4290283019,4289309097,4278215680,4289309097,4290623339,4287299723,4283788079,4294937600,4288230092,4287299584,4293498490,4287609999,4282924427,4281290575,4281290575,4278243025,4287889619,4294907027,4278239231,4285098345,4285098345,4280193279,4289864226,4294966e3,4280453922,4294902015,4292664540,4294506751,4294956800,4292519200,4286611584,4278222848,4289593135,4286611584,4293984240,4294928820,4291648604,4283105410,4294967280,4293977740,4293322490,4294963445,4286381056,4294965965,4289583334,4293951616,4292935679,4294638290,4292072403,4287688336,4292072403,4294948545,4294942842,4280332970,4287090426,4286023833,4286023833,4289774814,4294967264,4278255360,4281519410,4294635750,4294902015,4286578688,4284927402,4278190285,4290401747,4287852763,4282168177,4286277870,4278254234,4282962380,4291237253,4279834992,4294311930,4294960353,4294960309,4294958765,4278190208,4294833638,4286611456,4285238819,4294944e3,4294919424,4292505814,4293847210,4288215960,4289720046,4292571283,4294963157,4294957753,4291659071,4294951115,4292714717,4289781990,4286578816,4284887961,4294901760,4290547599,4282477025,4287317267,4294606962,4294222944,4281240407,4294964718,4288696877,4290822336,4287090411,4285160141,4285563024,4285563024,4294966010,4278255487,4282811060,4291998860,4278222976,4292394968,4294927175,4282441936,4293821166,4294303411,4294967295,4294309365,4294967040,4288335154],A.aF("ar<o,d>"))
B.cR=new A.bI([22,220,15,220,16,220,17,220,23,220,18,220,19,220,20,220,21,220,24,220,25,220,13,214,10,232,11,228,14,228,26,230,28,230,29,230,31,230,32,230,27,230,34,230,35,230,36,230,30,220,33,220,3,222,107,232,118,220,122,230,129,220,132,230,131,220],t.E)
B.d1=new A.f(0,5)
B.e4=new A.f(32,4)
B.e8=new A.f(4,6)
B.e9=new A.f(4,9)
B.eh=new A.f(64,8)
B.aw=new A.aL([0,0,0,0])
B.eS=new A.ak(0,0,0,0)
B.b3=new A.ak(0,0,0,1)
B.cX={thin:0,hairline:1,extralight:2,ultralight:3,light:4,regular:5,normal:6,book:7,medium:8,semibold:9,demibold:10,demi:11,bold:12,extrabold:13,ultrabold:14,black:15,heavy:16,italic:17,oblique:18,condensed:19,semicondensed:20,expanded:21,extra:22,semi:23,ultra:24}
B.eT=new A.bp(B.cX,25,t.M)
B.cU={literal:0,get:1,has:2,"!":3,"==":4,"!=":5,"<":6,"<=":7,">":8,">=":9,all:10,any:11,none:12,case:13,match:14,coalesce:15,step:16,interpolate:17,"interpolate-hcl":18,"interpolate-lab":19,zoom:20,"geometry-type":21,"to-string":22,"to-number":23,"to-boolean":24,"to-color":25,string:26,number:27,boolean:28,array:29,object:30,concat:31,upcase:32,downcase:33,"+":34,"-":35,"*":36,"/":37,"%":38,"^":39,min:40,max:41,round:42,floor:43,ceil:44,abs:45,sqrt:46,ln:47,log10:48,log2:49,length:50,in:51,"!in":52,"!has":53,at:54,format:55,"number-format":56,rgb:57,rgba:58,var:59,let:60,id:61,properties:62,"feature-state":63,image:64,typeof:65,collator:66,"resolved-locale":67,"is-supported-script":68,slice:69,"index-of":70,e:71,pi:72,ln2:73,"line-progress":74,"heatmap-density":75,sin:76,cos:77,tan:78,asin:79,acos:80,atan:81,within:82,distance:83,accumulated:84,"to-rgba":85,hsl:86,hsla:87,split:88,join:89,semiliteral:90,$images:91,$transition:92}
B.eU=new A.bp(B.cU,93,t.M)
B.eV=new A.de([1620,1621,1624,1756,1763,1767,1768,2250,2251,2253,2254,2255,2259,2291],A.aF("de<d>"))
B.cS={"raster-hue-rotate":0,"raster-saturation":1,"raster-contrast":2,"raster-brightness-min":3,"raster-brightness-max":4}
B.b4=new A.bp(B.cS,5,t.M)
B.cV={Arab:0,Syrc:1,Mong:2,Nkoo:3,Phag:4,Mand:5,Mani:6,Phlp:7,Adlm:8,Rohg:9,Sogd:10,Chrs:11,Ougr:12}
B.eW=new A.bp(B.cV,13,t.M)
B.cT={"user-agent":0,"accept-encoding":1}
B.eX=new A.bp(B.cT,2,t.M)
B.cj=s([],t.I)
B.eY=new A.hl(B.cj)
B.eZ=new A.ep(0,"left")
B.f_=new A.ep(1,"right")
B.f0=new A.ep(2,"center")
B.f1=new A.hq("cancelled",!1,!1)
B.f2=A.bc("C_")
B.f3=A.bc("C0")
B.f4=A.bc("bs")
B.f5=A.bc("cz")
B.f6=A.bc("x8")
B.f7=A.bc("fX")
B.f8=A.bc("x9")
B.f9=A.bc("a5")
B.fa=A.bc("m")
B.fb=A.bc("m7")
B.fc=A.bc("hy")
B.fd=A.bc("y9")
B.fe=A.bc("al")
B.ff=new A.hE(!1)
B.fg=new A.hE(!0)
B.fh=new A.eu(null,null,"vmap",B.Y)
B.aB=new A.eT(0,"yes")
B.aC=new A.eT(1,"no")
B.fi=new A.eT(2,"maybe")})();(function staticFields(){$.mZ=null
$.b1=A.b([],t.G)
$.u_=null
$.tb=null
$.ta=null
$.vs=null
$.vf=null
$.vD=null
$.q5=null
$.qk=null
$.rO=null
$.eR=A.b([],A.aF("n<p<m>?>"))
$.dB=null
$.f6=null
$.f7=null
$.rs=!1
$.E=B.j
$.xY=A.u(t.N,A.aF("ak?"))
$.fb=A.b([],A.aF("n<X<o,m?(x)>>"))
$.rq=A.u(t.N,t.v)})();(function lazyInitializers(){var s=hunkHelpers.lazyFinal
s($,"C2","vN",()=>A.qd("_$dart_dartClosure"))
s($,"C1","rX",()=>A.qd("_$dart_dartClosure_dartJSInterop"))
s($,"Cz","w9",()=>B.j.kZ(new A.qs()))
s($,"Cv","w6",()=>A.b([new J.fZ()],A.aF("n<el>")))
s($,"Ca","vQ",()=>A.bW(A.m6({
toString:function(){return"$receiver$"}})))
s($,"Cb","vR",()=>A.bW(A.m6({$method$:null,
toString:function(){return"$receiver$"}})))
s($,"Cc","vS",()=>A.bW(A.m6(null)))
s($,"Cd","vT",()=>A.bW(function(){var $argumentsExpr$="$arguments$"
try{null.$method$($argumentsExpr$)}catch(r){return r.message}}()))
s($,"Cg","vW",()=>A.bW(A.m6(void 0)))
s($,"Ch","vX",()=>A.bW(function(){var $argumentsExpr$="$arguments$"
try{(void 0).$method$($argumentsExpr$)}catch(r){return r.message}}()))
s($,"Cf","vV",()=>A.bW(A.uh(null)))
s($,"Ce","vU",()=>A.bW(function(){try{null.$method$}catch(r){return r.message}}()))
s($,"Cj","vZ",()=>A.bW(A.uh(void 0)))
s($,"Ci","vY",()=>A.bW(function(){try{(void 0).$method$}catch(r){return r.message}}()))
s($,"Ck","rY",()=>A.yb())
s($,"C5","fg",()=>$.w9())
s($,"C4","vO",()=>A.yl(!1,B.j,t.y))
s($,"Cp","w3",()=>A.xA(4096))
s($,"Cn","w1",()=>new A.nI().$0())
s($,"Co","w2",()=>new A.nH().$0())
s($,"Cm","w0",()=>A.cg("^[\\-\\.0-9A-Z_a-z~]*$",!1))
s($,"Ct","d3",()=>A.dG(B.fa))
s($,"Cu","w5",()=>{var r=A.AY()
return!A.xd(A.ws(A.y1("document") in r))})
s($,"Cq","w4",()=>{var r,q,p,o,n,m=t.S
m=A.u(m,m)
for(r=B.cL.ga6().gn(0);r.k();){q=r.gl()
p=q.a
for(q=A.y_(q.b).gn(0),o=p.length;q.k();){n=q.d
if(0>=o)return A.a(p,0)
m.m(0,n,p.charCodeAt(0))}}return m})
s($,"Cx","w8",()=>A.cg("[\\s\\p{C}\\p{M}\\p{Z}]",!0))
s($,"Cs","iB",()=>A.cg("^\\p{Nd}$",!0))
s($,"Cr","rZ",()=>A.cg("^\\p{Lu}$",!0))
s($,"Cw","w7",()=>A.cg("^[\\p{P}\\p{S}]$",!0))
s($,"Cl","w_",()=>A.b([A.e0(-1,-1),A.e0(1,-1),A.e0(1,1),A.e0(-1,1)],t.n))
s($,"C6","vP",()=>A.vl(0.6544984694978736))})();(function nativeSupport(){!function(){var s=function(a){var m={}
m[a]=1
return Object.keys(hunkHelpers.convertToFastObject(m))[0]}
v.getIsolateTag=function(a){return s("___dart_"+a+v.isolateTag)}
var r="___dart_isolate_tags_"
var q=Object[r]||(Object[r]=Object.create(null))
var p="_ZxYxX"
for(var o=0;;o++){var n=s(p+"_"+o+"_")
if(!(n in q)){q[n]=1
v.isolateTag=n
break}}v.dispatchPropertyName=v.getIsolateTag("dispatch_record")}()
hunkHelpers.setOrUpdateInterceptorsByTag({SharedArrayBuffer:A.dl,ArrayBuffer:A.dk,ArrayBufferView:A.ef,DataView:A.h7,Float32Array:A.cH,Float64Array:A.cI,Int16Array:A.h8,Int32Array:A.cJ,Int8Array:A.h9,Uint16Array:A.cK,Uint32Array:A.cL,Uint8ClampedArray:A.eg,CanvasPixelArray:A.eg,Uint8Array:A.ce})
hunkHelpers.setOrUpdateLeafTags({SharedArrayBuffer:true,ArrayBuffer:true,ArrayBufferView:false,DataView:true,Float32Array:true,Float64Array:true,Int16Array:true,Int32Array:true,Int8Array:true,Uint16Array:true,Uint32Array:true,Uint8ClampedArray:true,CanvasPixelArray:true,Uint8Array:false})
A.dm.$nativeSuperclassTag="ArrayBufferView"
A.eG.$nativeSuperclassTag="ArrayBufferView"
A.eH.$nativeSuperclassTag="ArrayBufferView"
A.cd.$nativeSuperclassTag="ArrayBufferView"
A.eI.$nativeSuperclassTag="ArrayBufferView"
A.eJ.$nativeSuperclassTag="ArrayBufferView"
A.aU.$nativeSuperclassTag="ArrayBufferView"})()
Function.prototype.$0=function(){return this()}
Function.prototype.$1=function(a){return this(a)}
Function.prototype.$2=function(a,b){return this(a,b)}
Function.prototype.$3=function(a,b,c){return this(a,b,c)}
Function.prototype.$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$5=function(a,b,c,d,e){return this(a,b,c,d,e)}
Function.prototype.$6=function(a,b,c,d,e,f){return this(a,b,c,d,e,f)}
Function.prototype.$1$1=function(a){return this(a)}
Function.prototype.$8=function(a,b,c,d,e,f,g,h){return this(a,b,c,d,e,f,g,h)}
Function.prototype.$9=function(a,b,c,d,e,f,g,h,i){return this(a,b,c,d,e,f,g,h,i)}
Function.prototype.$10=function(a,b,c,d,e,f,g,h,i,j){return this(a,b,c,d,e,f,g,h,i,j)}
Function.prototype.$1$0=function(){return this()}
Function.prototype.$2$0=function(){return this()}
Function.prototype.$1$2=function(a,b){return this(a,b)}
convertAllToFastObject(w)
convertToFastObject($);(function(a){if(typeof document==="undefined"){a(null)
return}if(typeof document.currentScript!="undefined"){a(document.currentScript)
return}var s=document.scripts
function onLoad(b){for(var q=0;q<s.length;++q){s[q].removeEventListener("load",onLoad,false)}a(b.target)}for(var r=0;r<s.length;++r){s[r].addEventListener("load",onLoad,false)}})(function(a){v.currentScript=a
var s=A.Be
if(typeof dartMainRunner==="function"){dartMainRunner(s,[])}else{s([])}})})()