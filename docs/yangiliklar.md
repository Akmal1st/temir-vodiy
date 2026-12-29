# Temir Vodiy 2.11.2: yangiliklar

- **Tepalik orti:** yonib yotgan korpus va yiqilgan robotlarning tepalik yopgan qismi ham endi körinmaydi.

# Temir Vodiy 2.11.1: yangiliklar

- **Panel ikonkalari:** hamma jamoa rangida obyektning öz rangida çiqadi (oldin faqat kök, qizil va sariq edi). Legion devorining ikonkasi va katta tasviri ham endi özinikidek.

# Temir Vodiy 2.11.0: yangiliklar

- **Yangi rakurs:** kamera 30° örniga 35,264° dan (haqiqiy izometriya) qaraydi, hamma obyekt şu burçakda qayta çizilgan.
- **Haqiqiy balandlik:** tepaliklar endi ekranda ham baland, ustidagi bino, birlik va daraxtlar bilan birga kötarilgan. Jarlik va pastliklar çuqur körinadi. Otiş, köriş va yuriş qoidalari özgarmadi.
- **Tepalik orti:** tepalik orqasidagi bino va birlikning pasti yopiladi, yopilgan qismi jamoa rangida körinib turadi. Jar devori terilgan toşdan yaxlit tabiiy qoyaga almaşdi.
- **Yangi köprik:** hamma xaritada zirh plitali harbiy pölat köprik, binolar bilan bir uslubda.
- **Yer yoriqlari:** tekis yerdagi töğri tört burçak jarliklar örnida egri-buğri, şoxçali tabiiy yoriqlar. Ustida köprik yöq, uçidan aylanib ötiladi. Eski saqlaşlardagi xaritalar özgarmaydi.
- **Devor:** jar ustidan ulanmaydi, zinapoya bölib qurilgan devor tekis qiya devorga aylanadi.
- **Saqlaş işonçliroq:** har saqlangan öyin va sozlamalarning oldingi nusxasi ham turadi. Fayl buzilsa, öyin öşa nusxani oçadi va buni aytadi. Avtosaqlaş işlamay qolsa ham ogohlantiradi.
- **Ekran silkinişi:** Sozlamalarda kamaytirsa yoki butunlay öçirsa böladi.
- **Musiqa va effektlar surgiçi:** balandlik surgiç böylab bir tekis özgaradi.
- **Xato jurnali:** dastur versiyasi, kompyuter turi va xatolarni öz papkasidagi `logs/godot.log` ga yozadi. U heç qayerga yuborilmaydi.

# Temir Vodiy 2.10.1: yangiliklar

- **Köpriklar batafsilroq:** fonarlar, feruza gumbaz va koşin, qum qoplari, osilgan ötlar, soya, suvdagi aks. Tunda fonarlar yonadi.
- **Kursorlar:** har amalning öz ikonkasi bor, bosilsa nima böliş oldindan körinadi.
- **Kamroq tugma:** törtta tugma böşadi (B, C, J, V).
  - **D:** örnaşiş, maşinaga çiqiş va tuşiş, ştabni joylaştiriş
  - **X:** holatlarni almaştiradi: joyida turiş, öt oçmaslik, odatdagi
  - **Probel:** yangi voqea joyiga, yana bosilsa tanlangan birliklarga ötadi
  - **H:** kamera bazaga ötadi, **Shift+H:** birliklar bazaga qaytadi

# Temir Vodiy 2.10.0: yangiliklar

2.9.0 dan keyingi hamma özgarişlar.

## Qisqaça

- **Binolarni kuçaytiriş:** Tadqiqot markazidan keyin har binoni narxining 2 baravariga kuçaytirsa böladi (**U**).
- **Örnaşiş (D):** Android qalqon ortiga çökkalaydi, artilleriya ötirib uzoqroqqa otadi.
- **Fraksiya tanklari:** Şimol va Legionning asosiy tanklari endi boşqa-boşqa.
- **Sayoz va çuqur suv:** robotlar qirğoq böylab suvda yuradi, yirik kemalar sayozga kirmaydi.
- **Marjon orollar** va yangi tabiat körinişi: tuproq yöllar, qoyalar, örmon, köpriklar.
- **Yangi köpriklar:** vodiyda toş arka va harbiy pölat köprik, çölda Qarşi köprigidek ğişt arka, qişda qor bosgan ğöla köprik. Har ğişt, toş, taxta va parçin alohida körinadi.
- **Birinçi işga tuşiş tezlaşdi:** yer rasmini tayyorlaş taxminan 10 baravar qisqardi.
- **Xaritalar endi simmetrik emas:** har tomonning yeri, suvi va konlari boşqaça, lekin imkoniyati teng.
- **"Qöş dara":** özimiz tuzgan birinçi tayyor xarita, 2–8 öyinçi uçun.
- **Energiya muhim böldi:** u yetmasa, minoralar 8 soniyadan keyin öçadi.
- **Panel sodda:** faqat yöli oçilgan narsalar körinadi.
- **Jang körinişi:** portlaş, krater, superqurol va yordam effektlari piksel-art uslubida qayta çizildi.

## Yangi imkoniyatlar

### Binolarni kuçaytiriş
Paneldagi uçinçi tugmani (**U**), keyin binoni bosing. 20–40 soniya davom etadi, bu payt bino işlamaydi (elektr stansiyasidan taşqari). Tayyor binoning poydevori qahrabo rangda yonadi.

| Bino | Nima beradi |
|---|---|
| Robot va Texnika zavodi | çiqqanlar Veteran, 50% tez |
| Elektr va Geotermal stansiya | energiya 3 baravar |
| Ruda zavodi | ruda 25% qimmat, tökiş 2 baravar tez |
| Ta'mirlaş ustaxonasi | tekin, 2 baravar tez va uzoqqa |
| Aerodrom | samolyotlar Veteran, qurollaniş va ta'mir 2 baravar tez |
| Kema zavodi | kemalar 2 baravar tez quriladi, ta'mir tez va uzoqroqqa |
| Tadqiqot markazi | bir vaqtda ikkita yaxşilaş |
| Pulemyot, Töp, Temir qalqon, Zenit | zarar va HP 2 baravar, masofa +1 katak |
| Relsli töp, Qum girdobi, koloniya minoralari | zarar 60% köp, masofa +1 katak |

Pulemyot, Töp, Temir qalqon va Zenitdan taşqari hamma binoda HP 50% oşadi. Ştab, superqurollar va Devor kuçaytirilmaydi, missiyalarda bu imkoniyat yöq.

### Örnaşiş va ötiriş (D)
- **Android:** çökkalab qalqon qöyadi, uzoqroq va tezroq otadi, 25% kam zarar oladi. Artilleriyadan esa 2 baravar köp zarar oladi.
- **Artilleriya:** ötirganda 10 örniga 13 katakka otadi, lekin 5 katakdan yaqinga ota olmaydi.
- Ikkalasi ham örnaşganda yurmaydi.

### Fraksiya tanklari
| Tank | Tomon | Xususiyati |
|---|---|---|
| Tezkor tank | Şimol | yurib ketayotganda kam zarar oladi |
| Nişonçi tank | Şimol | joyida tursa, öqi kuçliroq |
| Zirhli tank | Legion | old tomondan kam zarar oladi |
| Hujum tanki | Legion | snaryadi robotlarni sekinlaştiradi |

Missiyalar va eski saqlaşlarda umumiy tanklar qoladi.

### Suv
- **Sayoz suv** (qirğoqqa tegib turgan joy): robotlar yonida çuqur suv bor joyda 2 baravar sekin keçadi. Esminets va Radar kreyseri u yerga kirmaydi.
- **Suvosti kemasi** butun köprik ostidan ham ötadi, sayozda esa körinib qoladi.

### Xarita va joydan foydalaniş
- **Nosimmetrik xaritalar:** tasodifiy xaritaning bir yarmi ikkinçisining nusxasi emas. Bazalar yonidagi ruda miqdori teng, qolgan konlargaça yöl ham yaqin: öyin buni jang oldidan tekşiradi, notengini boşqasiga almaştiradi. Eski saqlaşlardagi xaritalar özgarmaydi.
- **Qöş dara:** daryo, köpriklar, qişloq, qal'a xarobasi va karyer bor xarita. Simmetriyasiz.
- **Krater:** superqurol va Töp zarbasidan keyin 2 daqiqa qoladi. Içidagi piyoda 25% kam zarar oladi, texnika 25% sekin yuradi.
- **Omonat qoyalar:** jar labidagi qoyani otib, pastdagilar ustiga ağdarsa böladi. Öz birliklaringiz ham zarar oladi.

## Özgargan qoidalar

- **Energiya:** yetmasa, minoralar 8 soniya batareyada işlab, keyin öçadi. Superqurollar ham uçmaydi. Missiyalarda eski qoida.
- **Pulemyot minorasi:** energiya talab qilmaydi: sarflamaydi va stansiyalar buzilsa ham otadi.
- **Devor:** Robot zavodi qurilgandan keyin oçiladi.
- **Oçiliş qoidalari:** har yönalişni öz binosi oçadi: robotlarni Robot zavodi, tanklarni Texnika zavodi, samolyotlar va zenitni Aerodrom, kemalarni Kema zavodi. Gorilla-mex, koloniya obyektlari va Köçma ştab uçun Ta'mirlaş ustaxonasi ham kerak, eng kuçlilari Tadqiqot markazidan keyin.
- **Yöldoş kuzatuvi:** Tadqiqot markazida $1000 ga ötkaziladi, xaritadagi qora pardani butunlay olib taşlaydi. Duşman esa faqat körinib turgan joyda bilinadi.
- **Olib taşlangan:** Kuç maydoni generatori, Qum-ruda bozori, Tezkor motor. Mustahkam korpus Zirh qoplama bilan birlaşdi. Eski saqlaşlarda işlayveradi.
- **Buyruq tugmalari:** 5x2 katakda, har birining joyi doimiy. Yangi tugma: ştabga qaytiş (**J**).
- **Öng tugma:** bosilsa bekor qiladi, bosib surilsa faqat xaritani suradi.

## Jangdagi tuzatişlar

- **Relsli töp** aniq qarab, bitta öqi eng köp zarar beradigan yönalişga otadi.
- **Temir qalqon** bir otişda 4 ta raketa uçiradi.
- **Samolyotlar** böş joyi bor Aerodromlarga taqsimlanadi va u yerda ta'mirlanadi. Kemalarni Kema zavodi ta'mirlaydi.
- **Kvadrokopter** yaradorni özi topadi, duşman tomonga yolğiz uçib ketmaydi.
- **Köprik** buzilsa, krater emas, qoldiği qoladi. Daryodagi köprik buzilsa, ostidan kemalar ötadi.
- **Muhandis** tezligi 34 dan 54 ga çiqdi.

## Körinişi

- Hujumçi vertolyot va Kvadrokopter yangi modelda, kema çökib ketadi.
- Yer silkinişi yerda yoriq qoldiradi, Legion raketasi, orbital nur va Ayoz qayta çizildi.
- Ruda qazişda heç narsa otilmaydi.
- Binolar, birliklar, vayrona va burğilar töğri tartibda, bir-birini töğri tösadi.
- "Orqaga" tugmasi hamma sahifada bir xil, bitta buyurtmada ham ×1 yoziladi.
- Jang yuklanayotganda oyna yiğiştirilsa ham yer töliq çiziladi. Uzilib qolgan tasodifiy xaritalar jangga çiqmaydi.

## Raqib

- Kuçaytiriş, örnaşiş, qoya ağdariş va yangi energiya qoidasidan u ham foydalanadi.
- Snayperni körgan robotlaringiz soniga qarab oladi, pulini bekorga sarflamaydi.

## Muvozanat

Raqib özi bilan 200 öyin öynagan turnir (15 daqiqadan, hamma özgarişlardan keyin, nosimmetrik xaritalarda):

| | Şimol yutdi | Legion yutdi | Hal bölmadi |
|---|---|---|---|
| Fraksiyalar | 20 | 28 | 152 |

Tirik qolgan bino va birliklar qiymati böyiça ikkala tomon deyarli teng. Koloniyalar orasida Vohalar biroz kuçsizroq, qolganlarining farqi tasodif darajasida.

## Koloniyalar va maşinaga çiqiş

- **Osmon porti:** Dron tödasi 140 örniga 180 HP, Desantda 4 örniga 5 ta Android. Raqib Desantni jang qilayotgan qöşiniga ham tuşiradi.
- **Port bandargohi:** jangovar texnikasi 10% örniga 15% qimmat, Yuk kemasi 240 örniga 300 soniyada töladi.
- **Maşinaga çiqiş:** atrofi band maşinaga robot yetolmay aylanib qolardi, endi yonidan çiqaveradi.

## Harakat, şikast va tabiat

- **Yöl beriş:** böş turgan birlik ötayotganga özi çetlanadi. "Joyida turiş" olgani qimirlamaydi.
- **Uçraşuv:** qarşi kelganlar bir-birini öng tomondan aylanib ötadi, tor yölakda tiqilib qolmaydi.
- **Yangi tösiq:** yöl ustiga bino yoki devor qurilsa, birlik darhol yangi yöl topadi.
- **Bino şikasti:** 75% HP dan pastda tutaydi, 50% dan pastda teşiladi va yonadi, 25% dan pastda köp binoning burçagi qulaydi.
- **Yer silkinişi yoriği:** bitta katta yoriq, şoxlari va tuproq qatlamlari bilan.
- **Buyurtma navbati:** har bölimda 30 tagaça birlik.
- **Ruda:** yirik kristallar yorilgan tuproqdan ösib çiqadi, kamaygani sari siyraklaşadi. Yangi janglarda kon doira emas, egilgan tomir şaklida: markazi zic, çeti siyrak. Jami miqdori özgarmagan.
- **Marjon orollar:** yarim orol örniga yangi xarita turi. Har baza öz orolida, boy konlar boşqa orollarda. Orollarni qum yölaklar va köpriklar boğlaydi. Köprik buzilsa, u yerdan kemalar ötadi.
- **Tuproq yöllar:** tasodifiy xaritalarda bazalar, konlar, köpriklar va neytral binolarni yöllar boğlaydi. Faqat köriniş: yuriş tezligi özgarmaydi.
- **Jar labi:** bino labdan bir katak içkarida quriladi, endi uçi havoda osilib qolmaydi. Devorni labning özigaça qursa böladi.
- **Şaharçalar:** uylar yakka turmaydi. Maydon atrofida 3–7 ta uy, tördagisi eng baland, yonidan köça ötadi, çetida tomorqalar.
- **Yer körinişi:** ğiştga öxşaş toş yölaklar örniga tuproqli yer. Çölda mayda donador qum, jar yonida uvalangan tuproq.
- **Tabiat körinişi:** qoyalar 10 xil şaklda (taxlangan plita, çöqqi, qalpoqli qoya), jar devorlari yirik bloklardan. Daraxtlar yorqinroq, örmonda ğölalar, tönkalar, butalar va qöziqorinlar bor.
- **Qiyalik:** qiyalikda yoğoç zinali tuproq yöl.
- **Raqib tiklanişi:** yagona yiğuvçisi ruda yetkazmay yöq bölsa ham, ştab bir marta zaxirasini yuboradi. Qoida ikkala tomonga bir xil.

## Ma'lum kamçiliklar

- **Vohalar** koloniyasi turnirda biroz kuçsizroq çiqdi.
- **Qöş dara:** 4–8 öyinçida bazalar yaqinidagi ruda teng emas.
- **Kuçaytirilgan minoralarning** jangdagi kuçi alohida ölçanmagan.
- **Windows** va boşqa videokartalarda bu versiya sinalmagan.
