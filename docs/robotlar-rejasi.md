# Robotlar tuzilmasi rejasi

Holati: **reja, öyinda hali heç narsa özgarmagan.** Har robotning bitta vazifasi va şunga xizmat qiladigan uçta imkoniyati bölsin, boşqa robot ularni takrorlamasin.

## Hozirgi muammo

Raqamlar teng pulga ötkazilgan janglar jadvalidan (`npm run godot:balance`).

| Takror | Nima bölyapti |
|---|---|
| Android, Minomyot-android, Gorilla-mex | Eng öxşaş uçlik: natijalari orasidagi farq atigi 0,20–0,25 (0 — bir xil; Android va Snayperda 0,62). Legionda beşta robotdan uçtasi bitta işni qiladi |
| Ştativ-snayper va Soya-android | Ikkalasi uzoqni köradigan, kuçsiz robot. Soya teng pulga hamma raqibga yutqazadi |
| Soya-android va Çayon-robot | Ikkalasi nişonni belgilaydi (+25% zarar) |
| Qöş-pulemyot mex va Gorilla-tank | Bir xil qurol, farqi faqat zirh va tezlik |
| Soya-mex | Soya-androidning maşinadagi nusxasi |

Nomlar ham mos emas: Legionning "Kentavr-raketa" si zanjirli, "Şar-muhandis" i tört oyoqli.

## Yangi tuzilma

Qoida: öyinçi "buni qaçon quraman?" degan savolga bitta javob topsin.

### Ikkala tomonda (3 ta)

| Robot | Yagona vazifasi | Qaçon quriladi | Özgariş |
|---|---|---|---|
| **Android** ($100) | arzon asosiy askar: joy egallaş, binoga kiriş | doim, köp sonda | yöq |
| **Raketaçi** ($350) | texnika va havoga qarşi | duşmanda tank yoki vertolyot bölsa | faqat nomi |
| **Muhandis** ($500) | bino egallaş va ta'mirlaş | neft, ustaxona yoki duşman binosi uçun | faqat nomi |

### Şimoliy Ittifoq: uzoqdan va yaşirin (2 ta)

| Robot | Yagona vazifasi | Qaçon quriladi | Özgariş |
|---|---|---|---|
| **Snayper** ($600) | uzoqdan bitta robotni yöq qiliş, artilleriyaga köz böliş | duşmanda qimmat robotlar bölsa | qimirlamasa 11 katakni köradi (hozir 9) |
| **Soya** ($800) | **qöporuvçi**: körinmay kirib, duşman binosini 30 soniya işdan çiqaradi | hujum oldidan minora, elektr yoki zavodni öçiriş uçun | yangi vazifa. Quroli va belgi qöyişi olinadi, sekin yurganda ham körinmas |

### Qizil Qum Legioni: zirh va olov (2 ta)

| Robot | Yagona vazifasi | Qaçon quriladi | Özgariş |
|---|---|---|---|
| **Minomyotçi** ($300) | bino, minora va garnizonga qarşi | duşman bazasini yoriş uçun | uzoqroq (5 → 6,5 katak, tayançda 8,5) va binoga kuçliroq, yurib ketayotgan robotga kuçsizroq |
| **Qalqonçi** ($550, hozirgi Gorilla) | zarbani öziga oliş | hujumning oldingi qatorida | yaqinidagi duşman avval unga otadi, HP köproq, zarari ança kamroq |

### Koloniyalar (2 ta)

| Robot | Yagona vazifasi | Özgariş |
|---|---|---|
| **Ta'mirçi dron** (Vohalar) | robotlarni ta'mirlaş | faqat nomi |
| **Çayon** (Çayon darasi) | nişonni belgilaş (+25% zarar) | yöq, endi bu işni faqat u qiladi |

Robotlar soni 9 ligiça qoladi, har tomonda 5 tadan (+1 koloniyada). Yöqoladigani — takror vazifalar.

## Robot va maşina (7 → 5 tur)

Robot maşinaga öz vazifasini beradi: Pulemyot (Android), Raketa, Snayper, Minomyot, Ta'mirçi (Muhandis). Soya-mex va Gorilla-tank olib taşlanadi: Soya va Qalqonçi maşinaga çiqmaydi.

## Har robotda uçta imkoniyat

Uçalasi ham robotning **bitta vazifasiga** xizmat qiladi, hammasi uç xil yöl bilan işlaydi:

| Turi | Qanday işlaydi |
|---|---|
| **Doimiy** | özi işlaydi, heç narsa bosilmaydi |
| **Buyruq** | `D` tugmasi yoki paneldagi tugma, keyin qayta tayyorlanadi. Hamma robotda bitta tugma |
| **Unvon** | tajriba bilan oçiladi. Jangçilarda 3 ta ğalaba, qurolsizlarda öz işi: Muhandisda minasi bitta duşmanni portlatsa, Soyada 1 ta qöporiş, dronda 300 HP ta'mirlaş |

### Ikkala tomonda

| Robot | Doimiy | Buyruq (`D`) | Unvon | Şakldagi belgisi |
|---|---|---|---|---|
| **Android** | **Saf:** yonida 3 ta Android bölsa, 15% tezroq otadi | **Yugurik:** 5 s 60% tezroq yuradi, bu payt otmaydi (20 s) | **Garnizon ustasi:** bino içidan 25% uzoqroq otadi | yelka antennasi; boldirdagi turbinalar yonadi; dubulğada durbin |
| **Raketaçi** | **Zenit:** havoga 1,5 katak uzoqroq otadi | **Zalp:** birdan 4 raketa, keyin 12 s öqlaydi | **Teşuvçi:** energiya qalqoni va gumbaz raketani töxtatmaydi | bittasi radar, bittasi blok; zalpda qopqoqlari oçiladi; raketa uçlari qizil |
| **Muhandis** | **Usta:** binoni egallaydi yoki töliq ta'mirlaydi | **Mina:** körinmas mina qöyadi, bir vaqtda 3 ta (yurib kelgan texnikaga 200 zarar) | **Qaytuvçi:** egallagandan keyin yöqolmaydi (bir marta), oddiy Muhandis bino içida qolib ketadi | qölida asbob; orqasida mina qutisi, qöyganda kamayadi; sariq dubulğa |

### Şimoliy Ittifoq

| Robot | Doimiy | Buyruq (`D`) | Unvon | Şakldagi belgisi |
|---|---|---|---|---|
| **Snayper** | **Kuzatuv:** 2 s qimirlamasa 11 katakni köradi | **Falaj öqi:** texnikani 4 s joyida töxtatadi, u ota oladi (20 s) | **Pistirma:** tinç turib otilgan birinçi öq 50% kuçli | uzun stvol; katta yaşil linza yonadi; stvolga himoya matosi |
| **Soya** | **Körinmaslik:** sekin yurganda ham körinmaydi, 3 katakdan payqaladi | **Qöporiş:** binoni 30 s öçiradi, keyin Soya 5 s körinib qoladi (40 s) | **Soxta nusxa:** qöporgandan keyin örnida 8 s aldamçi qoladi, duşman unga otadi | plaş; bilagida razryad moslamasi; yelkasida gologramma çiroği |

### Qizil Qum Legioni

| Robot | Doimiy | Buyruq (`D`) | Unvon | Şakldagi belgisi |
|---|---|---|---|---|
| **Minomyotçi** | **Bunker buzar:** garnizon içidagi robotlarga ham zarar yetadi | **Tayanç:** joyiga örnaşadi, masofasi 6,5 dan 8,5 katakka çiqadi, yurolmaydi | **Yondiruvçi:** tuşgan joyi 4 s yonadi | tikka quvur; orqa tayanç oyoqlar yerga tuşadi; snaryad uçi qizil |
| **Qalqonçi** | **E'tibor:** 3 katakdagi duşman avval unga otadi (aniq buyruq ustun) | **Devor:** qalqonini yerga qadaydi, oldidan kelgan zarar 60% kam, yurolmaydi | **Oxirgi qarşilik:** HP 30% dan tuşsa, 5 s yarim zarar oladi (bir marta) | qizil çiroqli niqob; katta qalqon yerga tuşadi; köksidagi reaktor yonadi |

### Koloniyalar

| Robot | Doimiy | Buyruq (`D`) | Unvon | Şakldagi belgisi |
|---|---|---|---|---|
| **Ta'mirçi dron** | **Ta'mir:** 3 katakdagi robotlarni tuzatadi | **Qayta yiğiş:** oxirgi 8 s da yiqilgan robotni 40% HP bilan tiklaydi (30 s) | **Qöş nur:** birdan ikki robotni tuzatadi | ta'mir nuri; ostida qisqiç; ikkinçi linza |
| **Çayon** | **Zang:** nişon 8 s 25% köp zarar oladi | **Zang tumani:** 2 katak doirada hammani belgilaydi (25 s) | **Çiritiş:** belgilangan nişon ta'mirlanmaydi | dum uçi; tumanda dum bezi kattalaşadi; tişlari yaşil |

### Takror emasligi

- Vaqtinça **töxtatiş**: Snayper faqat yurişni, Kriyo tank yuriş va otişni, Soya faqat binoni.
- **Himoya**: Qalqonçi faqat özini va faqat oldidan, Gumbaz maşinasi atrofdagilarni.
- **Ta'mir**: dron robotni, Ta'mirçi-mex texnikani, Muhandis binoni.
- **Yongan yer**: Minomyotçida unvon bilan, Taran tanki esa faqat yaqindan.

## Körinişi

Namunalardagi uslub: töqroq zirh, balandroq gavda, kiçikroq boş. Jamoa rangi yelka, tizza va çiziqlarda.

1. **Xaritada** (~20 piksel) robotning umumiy şakli va buyruq holati (tayanç, qalqon, yugurik) bilinadi. Mayda belgilar bu ölçamga siğmaydi.
2. **256x256 tasvirda** uçala imkoniyatning qismi aniq körinadi.
3. **Buyruq işlaganda** qism harakatlanadi yoki yonadi: tugmani bosmagan öyinçi ham nima bölganini körsin.
4. **Unvon** oçilganda robotda yangi qism yonadi, HP yonidagi belgi hozirgidek qoladi.

## Boşqaruv

- Hamma robotda bitta tugma: `D`. Aralaş guruhda har robot öz işini qiladi, imkoniyati tayyor bölmagani kutadi.
- Panelda uç ikonka: doimiysi doim yoniq, buyruqda qayta tayyorlaniş çiziği, unvon oçilguniça qulf.
- `D` köçma ştabni ham yoyadi. Guruhda ştab bölsa, faqat robotlar buyruq oladi, ştab panel tugmasi bilan yoyiladi.
- Maşinaga çiqqan robot imkoniyatlarini vaqtinça yöqotadi, tuşganda qaytadi.

## Bajariş tartibi

1. **Asos:** imkoniyatlar ma'lumoti (`balance.json`), `D` buyruği, qayta tayyorlaniş, qurolsizlar tajribasi, panel ikonkalari, saqlaş.
2. **Sinov juftligi:** Snayper va Qalqonçi töliq (uç imkoniyat, raqib, köriniş namunasi). Öynab körib, yoqsa davom etiladi.
3. **Asosiy uçtasi:** Android, Raketaçi, Muhandis.
4. **Qolgani:** Soya, Minomyotçi, ikki koloniya roboti.
5. **Maşinalar** (7 → 5) va eski saqlaşlardagi turlarni aylantiriş.
6. **Yakun:** kampaniya, qöllanma, ovozlar, balans jadvali.

Raqib har imkoniyatni öz bosqiçida örganadi: öyinçida bor narsa unda ham bölsin.

## Xavflar

- **Balans:** 27 ta imkoniyat birdan qöşilsa, nima buzganini topib bölmaydi. Şuning uçun bosqiçma-bosqiç, har biri alohida öçiriladigan.
- **FPS:** Saf, E'tibor va Pistirma har qadamda qöşnilarni qidiradi: 0,3 s da bir marta va `S.near` orqali.
- **Rasm hajmi:** har robotda hozir 304 ta sprite. Yangi holat faqat zarur 3 tasida (Minomyotçi, Qalqonçi, Raketaçi), qolganlariga effekt yetadi.

## Qaçon tayyor deyiladi

- Har imkoniyatning öz sinovi bor, raqib uni kamida bir marta işlatgan.
- Jadvalda Legionning uç jangçi roboti bir-biridan kamida 0,35 farq qiladi (hozir 0,20–0,25), har robotning kuçli raqibi va öljasi bor. Soya jadvalga kirmaydi, uni alohida sinov tekşiradi.
- Raqib eski raqibga qarşi kamida 65% yutadi.
- Eski saqlaşlar oçiladi, missiyalar yutsa böladigan bölib qoladi (Minomyot-android kampaniyada bor).
- Töliq va oynali sinovlar ötadi.

`birlashtirish-rejasi.md` dagi robotlarga oid 1-bosqiç örniga şu reja keladi.
