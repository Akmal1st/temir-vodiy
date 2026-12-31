# Dunyo parchalaridan tayyor xaritalar: reja

Maqsad: haqiqiy joylarning relyefidan "Tayyor xarita" röyxatiga yangi xaritalar qöşiş. Hozir bu faqat reja, kod yozilmagan.

## 1. Maʼlumot manbalari

Loyiha qoidasi: faqat CC0 yoki ruxsat berilgan litsenziyali maʼlumot.

| Maʼlumot | Manba | Litsenziya | Qaror |
|---|---|---|---|
| Balandlik | SRTM, 30 m ([USGS](https://www.usgs.gov/centers/eros/science/shuttle-radar-topography-mission-srtm)) | USGS oçiq tarqatadi va manbani körsatişni söraydi; "jamoat mulki" degani faqat ikkinçi darajali manbada körildi | **asosiy**; işlatişdan oldin USGS shartlarini öqiş |
| Balandlik (zaxira) | [Copernicus GLO-30](https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf) | bepul, lekin belgilangan matnda manba körsatiş majburiy | SRTM yaramasa |
| Yirik suv | [Natural Earth](https://www.naturalearthdata.com/about/) | jamoat mulki | 3–7 km li parça uçun juda dağal, faqat joy tanlaşda |
| Örmon | ESA WorldCover | tekşirilmagan | birinçi bosqiçga kirmaydi |
| Yöllar, binolar | OpenStreetMap | tekşirilmagan (ODbL deb bilaman) | işlatilmaydi |

Manba README'dagi "Grafika manbalari" bölimiga yoziladi. Öyinga faqat tayyor `map_<nom>.txt` kiradi, xom maʼlumot kirmaydi.

## 2. Masştab

112 lik xaritaning öynaladigan qismi taxminan 112×112 katak. 1 katak = 30 m bölsa, bu 3,4 km li kvadrat (SRTM bilan birga-bir), 60 m bölsa 6,7 km. Har joyga masştab alohida tanlanadi.

## 3. Yangi vosita: `tools/godot-yer.py`

Kirişi: SRTM `.hgt` fayli (oddiy sonlar jadvali, `numpy` yetarli), markaz koordinatasi, masştab, buriliş. Çiqişi: `map_book.gd` formatidagi fayl va köriş rasmi.

1. **Parçani kesiş** va katak töriga moslaş (ekrandagidek 45° burilgan).
2. **Balandlik:** öyinda faqat 4 daraja bor (−1, 0, 1, 2). Parça içidagi balandliklar ulush böyiça bölinadi, mayda doğlar silliqlanadi.
3. **Tik yon bağirlar** qoyaga aylanadi.
4. **Daryo:** balandlikdan suv oqimi hisoblanadi. Natija közga notöğri bölsa, chiziq qölda beriladi.
5. **Qiyaliklar va köpriklar** öyin qoidasi böyiça avtomatik qöyiladi.
6. **Öyin obyektlari** qölda beriladi: bazalar, konlar, neft va kuzatuv minoralari, uylar. Haqiqiy joyda bular yöq, tenglikni esa tekşiriş talab qiladi.

Haqiqiy relyef xarita muharriridagi fayl bilan bir xil formatda böladi, shuning uchun muharrirda ham tuzatiş mumkin.

## 4. Nomzod joylar

Maʼlumot yuklanmagan, shuning uchun bular faqat taxmin; relyefi körilgach tanlanadi.

| Joy | Kutilayotgan köriniş |
|---|---|
| Çorvoq atrofi | suv, qirğoq, atrofda toğlar |
| Zomin | örkaçli toğ va dara |
| Nurota etaklari | çöl va past toğ |
| Daryo vodiysi (keyin tanlanadi) | keng özan va keçuvlar |

Davlat çegarasi yaqinidagi joylar va siyosiy nomlar olinmaydi.

## 5. Öyinga qöşiş

- `MapBook.LIST` ga 102 dan boşlab raqam. Relizda çiqqan fayl keyin özgarmaydi, aks holda saqlaşlar buziladi.
- Jang sahifasidagi röyxatda "Dunyo: <joy>" nomi bilan, izohida joy va manba.
- Har xarita `xarita.tayyor` sinovidan ötadi: hamma bazaga yöl, konlar va nuqtalargaça masofa tengligi, qiyalik va suv cheti xatosiz.

## 6. Bosqiçlar

1. Bitta joy bilan sinov: parça kesiş, rasm köriş, sizning baholaşingiz.
2. Vosita va birinçi öynaladigan xarita.
3. Sinovlar va raqibga qarşi öyin.
4. Qolgan xaritalar.

## Asosiy xavflar

- **4 daraja yetmasligi:** baland toğ tekis poğonalarga aylanib qoladi. Bu 1-bosqiçda körinadi.
- **Tenglik:** haqiqiy relyef bazalarga teng emas. Parçani siljitiş yoki qölda tuzatiş kerak böladi.
- **Katak tekisligi:** 30 m li maʼlumotda mayda jarlar va tor daryolar yöqoladi.
