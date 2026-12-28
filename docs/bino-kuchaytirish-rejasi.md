# Binolarni kuçaytiriş rejasi

Holati: **bajarildi** (2026-12-28). Qoidalar `balance.json` dagi `PLUS` da, kodi `Economy` (`plus_*`). Foydalanuvçi taklifi: har binoni hozirgi narxiga nisbatan 2 baravar pul tölab kuçaytirsa bölsin.

## Asosiy qoida

Kuçaytiriş 2 baravar qimmat, demak, şu pulga **yana ikkita şunday bino** qursa böladi. Kuçaytirilgan bino şundan foydali bölmasa, uni heç kim bosmaydi. Şuning uçun har bino yo uçta binoning işini bitta joyda qiladi, yo köpaytirib olib bölmaydigan narsa beradi.

- Har binoda bitta daraja: oddiy → kuçaytirilgan.
- Hammasiga umumiy: HP 50% oşadi.
- Boşqa afzalligi: joy va himoya tejaladi. Kamçiligi: buzilsa, köp pul birdan yöqoladi.

## Kim nima oladi

| Bino | Narxi | Kuçaytiriş | Nima beradi |
|---|---|---|---|
| Elektr stansiyasi | $300 | $600 | energiya 100 → 300 |
| Ruda zavodi | $2000 | $4000 | şu yerga tökilgan ruda 25% qimmat, tökiş 2 baravar tez |
| Robot zavodi | $400 | $800 | **robotlar veteran bölib çiqadi** (foydalanuvçi qarori), 50% tez |
| Texnika zavodi | $1800 | $3600 | **texnika veteran bölib çiqadi** (foydalanuvçi qarori), 50% tez |
| Ta'mirlaş ustaxonasi | $800 | $1600 | radiusi 3 → 6 katak, ta'mir 2 baravar tez va tekin |
| Aerodrom | $1400 | $2800 | qurollaniş va ta'mir 2 baravar tez, samolyotlar 1 daraja tajriba bilan |
| Kema zavodi | $1000 | $2000 | 2 baravar tez, ta'mir radiusi kengroq |
| Tadqiqot markazi | $1500 | $3000 | bir vaqtda ikkita yaxşilaş |
| Pulemyot, Töp, Temir qalqon, Zenit | $500–900 | $1000–1800 | zarar 2 baravar, HP 2 baravar, masofa +1 katak |
| Relsli töp, Qum girdobi, koloniya binolari | $1400–2200 | $2800–4400 | zarar yoki ta'siri 60% köp, masofa +1 katak |

**Kuçaytirilmaydi:** superqurollar (muvozanatni buzadi), Devor (arzon va köp), neytral binolar.

**Ştab** ham kuçaytirilmaydi (foydalanuvçi qarori).

## Qanday işlaydi

1. Panelda Ta'mirlaş va Sotiş yonida uçinçi rejim: **Kuçaytiriş (U)**. Tugma bosiladi, keyin bino bosiladi.
2. Pul birdan emas, 20–40 soniya davomida yeçiladi. Pul tugasa, kutib turadi.
3. Şu payt bino **işlamay turadi**: minora otmaydi, zavod işlab çiqarmaydi. Jang örtasida bosiş xavfli bölsin. Elektr stansiyasi bundan mustasno.
4. Yana bosilsa, bekor böladi va pul qaytadi.
5. Faqat **Tadqiqot markazi** qurilgandan keyin oçiladi (foydalanuvçi qarori). Ungaça tugma körinmaydi. Markaz buzilsa, yangi kuçaytiriş boşlab bölmaydi, boşlangani töxtab turadi, tayyorlari esa işlayveradi.
6. Sotilsa, kuçaytirişga ketgan pulning ham yarmi qaytadi. Egallangan bino kuçaytirilganiça qoladi.

## Körinişi

Bino burçaklarida qahrabo çiroqli uçta zirhli ustun (`WorldView._draw_posts`), maʼlumot oynasida belgi. Har binoga alohida yangi model yasalmagan.

## Raqib

U ham qiladi (Örta va Qiyin): avval Elektr stansiyasi (joyi kam bölsa), keyin Texnika zavodi, keyin hujum köp keladigan tomondagi minoralar. Faqat Tadqiqot markazidan keyin va puli ortiqça bölganda.

## Xavflari

| Xavf | Çorasi |
|---|---|
| Uç baravar kuçli minoralar öyinni çözib yuboradi | hammasi birdan qöşildi (foydalanuvçi qarori), raqamlari `PLUS` da sozlanadi |
| Bitta stansiyaga tayanib, energiya birdan öçadi | batareya qoidasi bor, raqib stansiyani nişonga oladi |
| Eski saqlaşlar | yangi maydon standart qiymatda, missiyalarda öçiq |
