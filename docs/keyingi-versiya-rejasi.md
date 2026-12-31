# Keyingi versiya rejasi: 2.12

Holati: **reja.** Uzoq muddatli reja `yangilanish-rejasi.md` da (u 2.11 davrida tuzilgan).

**Versiyaning maqsadi:** katta jang ravon bölsin va öyin Android'da GitHub orqali tarqatiladigan holga kelsin.

## Bosqiçlar

Har bosqiç oldingisidan keyin boşlanadi. Mezon bajarilmasa, keyingisiga ötilmaydi.

### 1. Tayyor işni mustahkamlaş

| Iş | Mezon |
|---|---|
| Commit qilinmagan özgarişlarni mavzu böyiça commit qiliş: tezlik; grafika (zarraçalar, yoruğ yöl, kölmaklar); çizish keşi va hujjatlar | har commit sinovlardan ötadi |
| `android` branchini push qilib, `main` ga birlaştiriş | töliq va oynali sinovlar ötadi |

Commit qilingan: yangi modellar, Android boşqaruvi. Commit qilinmagan: tez yuklaniş, 25–30% tez xarita yaratiş, zarraçalar, çizish keşi.

### 2. Ölçaş

Tuzatişdan oldin nima oğirligini aniq biliş.

- Öyin qadamining qaysi qismi vaqt olyapti: harakat, töqnaşuv, nişon tanlaş, yöl topiş, raqib.
- Birliklarni skriptda tayyorlaşning qaysi qismi oğir.
- Telefonda FPS: 50, 150 va 300 birlik bilan. Telefondagi çegara hozir nomaʼlum.

Mezon: vaqtning köp qismini olayotgan ikki-uç funksiya jadvalda körsatilgan.

### 3. Tezlik

| Iş | Hozir | Maqsad |
|---|---|---|
| 300 birlik, kompyuter (HD 630) | 26 FPS | 50 FPS dan yuqori |
| 100 birlik, kompyuter | 75 FPS | pasaymaydi |
| Jang sahifasida xaritani oldindan yaratiş | yöq | oddiy xaritada kutiş 1 s dan kam |

Qoida: simulyatsiya natijasi özgarmasin (saqlaşlar va sinovlar bilan tekşiriladi). GDScript tuzatişlari yetmasa, eng oğir funksiyani C++ ga ötkaziş alohida muhokama qilinadi.

### 4. Android'ni tarqatişga tayyorlaş

| Iş | Nega kerak |
|---|---|
| **Reliz kaliti** yaratiş; uni va parolini siz saqlaysiz | hozirgi APK sinov (debug) kaliti bilan. Kalit keyin almaşsa yoki yöqolsa, öyinçilar yangilay olmaydi: ilovani öçirib, qayta örnatişga töğri keladi |
| `version/code` ni har relizda oşiriş, `version/name` ni yoziş | hozir 1 va böş |
| Telefonda bitta töliq jang: boşqaruv, zarraçalar, yangi modellar, saqlaş | bu özgarişlar telefonda hali körilmagan |
| Örnatiş yöriqnomasi (nomaʼlum manbadan ruxsat beriş) | GitHub'dan yuklagan öyinçi uçun |

Mezon: reliz APK boşqa telefonga ham örnatiladi va oldingi versiya ustiga yangilanadi.

### 5. Reliz

Yangiliklar matni va qöllanma, Linux, Windows va Android fayllari, nazorat yiğindisi, GitHub relizi. Eʼlon qiliş faqat sizning roziligingiz bilan.

## 2.12 ga kirmaydi

- Haqiqiy joylardan xaritalar (`dunyo-xaritalari-rejasi.md`): 2.13.
- `yangilanish-rejasi.md` dagi qolgan bandlar (Radar kreyseri quroli, vertolyot izohi, Qöş dara rudasi): 2.13, oldin dolzarbligi tekşiriladi.
- Xarita muharriri.
- Google Play va boşqa dökonlar.

## Xavflar

| Xavf | Belgisi | Çora |
|---|---|---|
| FPS maqsadiga GDScript bilan yetib bölmaydi | 2-bosqiçda vaqt köp funksiyaga tarqalgan | maqsadni pasaytiriş yoki birlik sonini çeklaş haqida siz qaror qilasiz |
| Tezlaştiriş saqlaşlarni buzadi | `saqlash.eski_fayllar` yoki xarita izlari özgaradi | özgariş qaytariladi |
| Telefon sekin çiqadi | 2-bosqiç ölçovi | telefonda past sifat odatiy böladi |
| Windows fayli sinalmagan | bu kompyuterda Windows yöq | relizdan oldin Windows'da oçib köriş kerak |

## Qarorlar

- Android hozirça GitHub orqali tarqatiladi.
- `stil/` dagi spraytlar Gemini'da yaratilgan. Ular öyinga kirmaydi: modellar özimizniki, spraytlar faqat namuna böldi. Keyin kiritmoqçi bölsak, avval Gemini shartlarini öqiş kerak.
- Xarita muharriri kerak emas.

## Sizdan kerak böladigan narsalar

1. 2-bosqiçda telefonni USB orqali ulaş.
2. 4-bosqiçda reliz kalitini saqlaş joyini tanlaş.
3. Reliz oldidan Windows kompyuterda bir marta oçib köriş.
