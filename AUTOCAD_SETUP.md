# ArzuCAD ↔ AutoCAD ulanish qo'llanmasi

ArzuCAD AutoCAD bilan **ikki yo'l** orqali ishlaydi. Ikkalasi ham macOS va Windows
AutoCAD'da ishlaydi — chunki ular AutoCAD'ning standart, platformaga bog'liq
bo'lmagan imkoniyatlaridan (DXF fayl va `.scr` skript) foydalanadi.

## Eng oddiy yo'l — DXF (plagin shart emas)

1. ArzuCAD'da chizmani yarating (AI'dan so'rang).
2. O'ng paneldagi **"DXF ochish"** tugmasini bosing.
3. ArzuCAD `arzucad.dxf` faylini yozadi va uni standart dastur bilan ochadi.
   AutoCAD o'rnatilgan bo'lsa — to'g'ridan-to'g'ri AutoCAD'da ochiladi.
   Yoki AutoCAD'da: `OPEN` → `arzucad.dxf` ni tanlang.

DXF — Autodesk'ning hujjatlashtirilgan matn formati. Har qanday AutoCAD
(Mac/Windows) va bepul ko'ruvchilar uni o'qiydi. Plagin, internet shart emas.

## Jonli ko'prik — `.scr` skript (bir marta sozlanadi)

Bu usulda ArzuCAD chizganini siz AutoCAD'da bitta buyruq bilan, joriy
chizmangiz ustiga chizdirasiz.

1. ArzuCAD'da AI'ga "AutoCAD'ga yubor" deb ayting yoki `push_to_autocad`
   ishlaydi — u **sinx papkasiga** uchta fayl yozadi:
   - `arzucad.dxf` — to'liq chizma
   - `arzucad.scr` — AutoCAD'ning o'z buyruqlari (LINE, CIRCLE, PLINE...)
   - `arzucad.lsp` — kichik yuklovchi
   Papka manzili: Sozlamalar → "DXF / AutoCAD sinx papkasi"
   (bo'sh bo'lsa: `~/Documents/ArzuCAD`).

2. AutoCAD'da bir marta yuklang (buyruq satriga):
   ```
   (load "/Users/SIZ/Documents/ArzuCAD/arzucad.lsp")
   ```
   (manzilni ArzuCAD ko'rsatgan yo'lga almashtiring)

3. Endi har safar ArzuCAD chizmani yangilaganda, AutoCAD'da shunchaki yozing:
   ```
   ARZU
   ```
   — joriy `arzucad.scr` ijro etiladi va chizma chiziladi, so'ng `ZOOM Extents`.

> Maslahat: `.scr` skriptni qo'lda ham yuklash mumkin — AutoCAD'da `SCRIPT`
> buyrug'i → `arzucad.scr` ni tanlang.

## macOS'da AutoCAD bo'lmasa ham sinash

ArzuCAD'ning o'zida **ichki 2D ko'ruvchi** bor (o'ng panel). AI chizgan har bir
chiziq, aylana, devor, o'lcham real vaqtda shу yerda ko'rinadi. Ya'ni AutoCAD
o'rnatilmagan Mac'da ham agentni to'liq sinab ko'rasiz: chizma to'g'ri
chiqayotganini ko'rasiz, keyin DXF qilib istalgan kompyuterdagi AutoCAD'da
ochasiz.

## Birliklar

Barcha koordinatalar **millimetrda**. (0,0) — pastki chap burchak, +X o'ngga,
+Y yuqoriga (standart CAD). DXF'da `$INSUNITS = 4` (mm) belgilangan.
