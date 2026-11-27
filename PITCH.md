# PITCH.md – Účtenky z terminálu (tím Vltava, 4FIS Hackathon 2026)

Zadanie: Česká spořitelna, „Za hranicemi bankovní aplikace“.
Nápad: priložíš kartu v Lidli a v George hneď vidíš celý bloček, každú položku a cenu. Z bločkov ti George spraví analýzu nákupov.

Dôležité pred pitchom: **nikdy nehovoriť „banka bude predávať dáta“ a „hodnotíme riziko klienta podľa alkoholu“.** Prečo, je v časti 4.

---

## 1. Pitch (zhruba 4 minúty)

1. **Hák (15 s):** „Kedy ste naposledy hľadali bloček? A kde skončil ten dnešný?“ (ukázať pokrčený bloček)
2. **Problém (30 s):** papier, ktorý nikto nechce, stratené bločky pri reklamácii, a banka vidí len „Lidl −547,90 Kč“, nie čo za tým je.
3. **Prepojenie so zadaním (15 s):** „Za hranicemi bankovej aplikácie: interakcia s bankou nie je formulár. Priložíte kartu a banka vám rozumie.“
4. **Živé demo (90 s):**
   - Přehled → „Zaplatit u terminálu“ → „Přiložit kartu k terminálu“ → „Zaplaceno · Účtenka přijata“ → „Zobrazit účtenku“ (položky, DPH, karta, terminál).
   - Extra → „Co nakupujete“ → „Na co utrácíte“ → „Mohli jste ušetřit ~118 Kč“ (jogurt v Lidli 9,90 Kč vs. Albert 12,90 Kč).
5. **Ako to funguje (30 s):** jeden slajd: pokladňa → bloček + ID platby → sieť digitálnych bločkov (Mastercard / Visa) alebo API reťazca → ČS spáruje s platbou → George. Fázy: QR sken dnes → pilot s 1 reťazcom → napojenie na siete → celý trh s EET 2.0 (2027).
6. **Výhody pre všetkých (30 s):**
   - Klient: žiadny papier, reklamácia bez hľadania bločku, prehľad, kde ušetriť.
   - Obchodník: menej papiera, menej sporov, nový kanál k zákazníkovi (aj bez Lidl Plus).
   - Banka: denný kontakt s klientom, menej sporov a chargebackov, ponuky platené obchodníkmi (Moneyback), lepší FIT.
7. **Dôvera (15 s):** „Zapína to klient. Dáta neopúšťajú banku. Nikoho nehodnotíme podľa toho, čo si kúpil.“
8. **Záver:** „Bloček ste dnes vyhodili naposledy.“

---

## 2. Otázky poroty a odpovede

Každá otázka má krátku odpoveď na vyslovenie a pod ňou podklady.

### „Odkiaľ zoberiete dáta?“

**Povedať:** „Od obchodníka, z jeho pokladne. Terminál pozná len sumu, položky má pokladňa. Tá pošle bloček s ID platby a my ho spárujeme s transakciou kartou.“

- Platobná transakcia položky nenesie. Má ich pokladničný systém (ECR), ktorý terminálu posiela sumu.
- Párovanie: ID transakcie, čas, suma, ID terminálu a obchodníka, token karty (PAR, funguje aj pre Apple Pay).
- Pokladničné protokoly na to pole už majú, napr. Monet+ Switchio ECR v6 má `externalTransactionId`.
- **V Česku dáta nedá štát.** EET 2.0 (zákon č. 180/2026 Sb., účinný od 1. 1. 2027) eviduje aj bezhotovostné platby na prevádzke, ale podľa § 17 ods. 1 posiela finančnej správe iba „celková částka evidované tržby“, číslo pokladne, poradové číslo a čas. Položky ani DPH nie. Na rozdiel od slovenskej eKasy štát nie je zdroj, zdrojom musí byť obchodník.

### „Ako by ste to spravili v Česku?“

**Povedať:** „Nemusíme nič vymýšľať. Mastercard aj Visa už siete na digitálne bločky majú, ČS sa napojí ako banka karty. S reťazcami, ktoré už digitálne bločky majú, začneme priamym API.“

1. **Existujúca sieť:**
   - Mastercard Ethoca Digital Receipts doručuje bločky do bankových appiek (U.S. Bank, 2025).
   - Sicredi (Brazília): SKU, množstvá a sumy v appke, s bločkom pracoval každý 4. držiteľ karty, banka sa vyhla 22 % potenciálnych chargebackov (údaje Mastercardu).
   - ReceiptHero (Fínsko, partner Visa aj Mastercard): Nordea, SEB/Eurocard. Pre obchodníka je základ zadarmo, dodávateľ pokladne dostane podiel z výnosu.
   - Barclays (UK) s Flux: opt-in pre všetkých držiteľov debetných kariet (2021).
2. **Priame API s reťazcom:** Lidl Plus v Česku už má „Chci pouze elektronickou účtenku“, digitálne bločky zavádzajú aj Kaufland a Billa. Dáta už digitálne existujú, stačí ich poslať aj banke.
3. **Cez acquirera:** príjem kariet pre ČS robí Global Payments s.r.o. (spoločný podnik, Erste 49 %). Cesta k tisíckam terminálov a pokladní.
- **Záloha od prvého dňa:** sken QR alebo fotky bločku, funguje všade bez partnerov.
- **Načasovanie:** EET 2.0 pripojí od 1. 1. 2027 každú pokladňu online. Zákon nepredpisuje tlač bločku, ten sa podľa ministerstva vydáva len na vyžiadanie. Vláda v roku 2024 schválila zámer MPO na digitálne bločky (zatiaľ nie zákon). Trh sa presúva z papiera na digitál práve teraz.

### „Treba zmenu na POS?“

**Povedať:** „Terminály meniť netreba. Pokladňa musí poslať bloček ďalej. Veľké reťazce to už robia pre vlastné appky, menším to vyrieši dodávateľ pokladne.“

- Veľké reťazce: úprava backendu, ten istý bloček ako do Lidl Plus pošlú aj do siete.
- Malí obchodníci: dodávateľ pokladne. Kvôli EET 2.0 bude pokladne aj tak aktualizovať.
- Terminál: iba odovzdá ID transakcie, kanál pokladňa–terminál existuje.

### „Treba ešte niečo?“

1. Súhlas klienta v George (opt-in), ako pri ReceiptHero.
2. Zmluvy s obchodníkmi o použití dát. Pravidlá Mastercardu povoľujú obchodníkovi použiť ďalšie osobné údaje iba na doručenie bločku.
3. Párovací systém v banke.
4. Klienti iných bánk: siete Visa/Mastercard sú otvorené každej banke, obchodník robí jedno napojenie.
5. Okrajové prípady: platba časť kartou a časť stravenkou („Kartou X z Y“), vrátenie tovaru, zdieľaná karta (bločky vidí len držiteľ karty).

### „Nie je to proti zákonu?“

**Povedať:** „Ukazovať klientovi jeho vlastný bloček je služba, o ktorú požiadal. Hranica je profilovanie: nehodnotíme ho podľa nákupov a jeho dáta nepredávame.“

- Digitálny bloček: zákon č. 180/2026 Sb. (EET 2.0) o bločku pre zákazníka nehovorí vôbec, slovo „účtenka“ v ňom nie je. Povinnosť vydať doklad vyplýva z iných predpisov: zo zákona o ochrane spotrebiteľa (doklad na žiadosť spotrebiteľa) a pri platiteľoch DPH z daňových predpisov. Formu (papier či elektronicky) tieto pravidlá podľa komentárov neurčujú. Bloček do appky teda nie je proti ničomu, ak ho klient môže dostať aj na papieri. Lidl uvádza, že pri čisto elektronickom bločku sa dá reklamovať.
- GDPR: SD EÚ, rozsudok Lindenapotheke (2024): údaje o nákupe liekov sú údaje o zdraví. ICO pokutovalo Easylife za odvodzovanie zdravia z nákupov. Preto žiadne hodnotenie rizika podľa alkoholu, položky z lekární do analýz nedávať (alebo len s výslovným súhlasom).
- Bankové tajomstvo (§ 38 zákona o bankách): predaj dát o konkrétnych ľuďoch nie. Ponuky platené obchodníkom vnútri appky a anonymné agregované štatistiky áno.

### „Prečo by do toho Lidl išiel?“

- Bločky už digitalizuje, cez banku dosiahne aj na zákazníkov bez Lidl Plus.
- Menej sporov: Mastercard odhaduje 15 až 70 dolárov nákladov na jeden spor pre banku aj obchodníka.
- Ponuky na položky v Moneyback: nový kanál k zákazníkovi.

### „Prečo nie Lidl Plus?“

„Lidl Plus ukáže iba Lidl. George ukáže všetky obchody na jednom mieste, bez ďalšej appky a bez vernostnej karty, a rovno pri platbe.“

### „Čím ste originálni, keď to už existuje?“

„Technológia je overená v zahraničí, v Česku ju žiadna banka zatiaľ nemá (o žiadnej sme nenašli). Pridaná hodnota je analýza: kde nakúpite lacnejšie, na čo idú peniaze, napojenie na FIT. A načasovanie: EET 2.0 v roku 2027 presúva celý trh na digitálne bločky.“

### „Ako na tom zarobíte?“

- Ponuky na konkrétne položky platené obchodníkom (Moneyback), dáta neopustia banku.
- Anonymné agregované prehľady pre obchodníkov (len opt-in, dostatočne veľké skupiny).
- Menej sporov a hovorov na call centrum.
- Engagement: George sa otvára po každom nákupe.

---

## 3. Biznis model v skratke

| Kto | Čo získa | Čo platí / dáva |
|---|---|---|
| Klient | žiadny papier, reklamácie, prehľad, úspory | súhlas so zapnutím |
| Obchodník | menej papiera a sporov, kanál k zákazníkovi | bločky cez API alebo sieť, platené ponuky |
| Banka | engagement, menej sporov, lepšia kategorizácia, FIT | párovanie, appka, bezpečnosť dát |

---

## 4. Čo nehovoriť (a čím to nahradiť)

| Nehovoriť | Prečo | Povedať namiesto toho |
|---|---|---|
| „Banka môže dáta predávať“ | bankové tajomstvo, GDPR, dôvera | „Dáta neopúšťajú banku. Obchodníci platia za ponuky v appke, nie za dáta.“ |
| „Lepšie riziko podľa alkoholu“ | citlivé údaje, profilovanie, reputácia | „Pomôžeme klientovi ušetriť (FIT), nehodnotíme ho.“ |
| „Vymysleli sme novú technológiu“ | porota vie, že Ethoca/ReceiptHero existujú | „Prinášame overenú vec do Česka, s analýzou a v správnom čase.“ |

---

## 5. Overené k 27. 11. 2026

### EET 2.0 = zákon č. 180/2026 Sb., o evidenci tržeb
- Zákon zo dňa 9. 9. 2026, prezident podpísal 17. 9. 2026. Dátum vyhlásenia sa v zdrojoch líši (7. 10. alebo 15. 10. 2026), presný deň nebolo možné prečítať priamo z e-Sbírky.
- Účinnosť: 1. 1. 2027 (§ 36), niektoré prípravné ustanovenia skôr.
- § 17 ods. 1: dátová správa obsahuje DIČ/identifikáciu poplatníka, prevádzku, pokladňu, poradové číslo, dátum a čas a „celková částka evidované tržby“. **Žiadne položky, žiadne DPH.**
- § 5 ods. 1 písm. b): evidujú sa aj platby „bezhotovostním převodem“ na prevádzke, teda aj kartou. Slovo „karta“ v texte nie je, je to výklad.
- **O bločku pre zákazníka zákon nehovorí vôbec.** „Účtenka na vyžiadanie“ je výklad ministerstva a komentárov: zákon tlač neprikazuje a doklad sa vydáva podľa iných predpisov.
- Pre pitch: „EET 2.0 posiela štátu len súčty. Položky má iba obchodník, preto ich musí poslať on.“

### Návrh MPO na digitálne bločky
- August 2024: vláda schválila balík 22 opatrení MPO proti byrokracii. Jedno z nich: uzákoniť elektronické a digitálne bločky v jednotnom formáte (appka, e-mail, QR), papier len na vyžiadanie.
- Ďalší stav sme nenašli: žiadny zdroj neuvádza, že by návrh prešiel Snemovňou. Volebné obdobie skončilo voľbami v októbri 2025, takže ak sa nestihol, nie je platný.
- Pre pitch: „Vláda už v roku 2024 povedala, že chce digitálne bločky. Zákon zatiaľ chýba, štandard ešte nie je, a práve preto je to príležitosť pre banku.“ **Nehovoriť, že zákon o digitálnej účtenke platí.**

### Stále treba
- Čísla od Mastercardu (Sicredi, náklady sporov) uvádzať ako „podľa Mastercardu“.
- Ak by sa porota pýtala na presné znenie spotrebiteľského zákona: doklad na žiadosť spotrebiteľa, forma neurčená. Odporúčame neísť do detailu paragrafov.

---

## 6. Zdroje

- [Zákony pro lidi – 180/2026 Sb., o evidenci tržeb (plné znenie)](https://www.zakonyprolidi.cz/cs/2026-180)
- [eet.gov.cz – Informační servis (vyhlášení zákona, podpis prezidenta)](https://eet.gov.cz/cs/informacni-servis)
- [Weinhold Legal – EET 2.0 od ledna 2027](https://www.weinholdlegal.com/cs/legal-update/eet-2-0-nova-elektronicka-evidence-trzeb-od-ledna-2027)
- [MPO – vláda schválila 22 opatření na snížení byrokracie](https://mpo.gov.cz/cz/rozcestnik/pro-media/tiskove-zpravy/snazsi-zivot-pro-podnikatele--vlada-schvalila-22-opatreni-na-snizeni-byrokracie---282676/)
- [TN Nova – papírovou účtenku jen na vyžádání, schválila vláda](https://tn.nova.cz/zpravodajstvi/clanek/570585-papirovou-uctenku-jen-na-vyzadani-schvalila-vlada-ma-to-setrit-papir)
- [ČT24 – elektronické účtenky místo papírových](https://ct24.ceskatelevize.cz/clanek/domaci/elektronicke-uctenky-misto-papirovych-ty-by-v-budoucnu-mohly-byt-jen-na-vyzadani-349328)
- [ePravo – EET 2.0 od 2027 (karty, QR, rozsah dát)](https://www.epravo.cz/top/aktualne/eet-20-je-na-svete-od-ledna-2027-budou-podnikatele-evidovat-i-platby-kartou-a-qr-kodem-121639.html)
- [MF ČR – Sněmovna stvrdila zavedení EET 2.0](https://mf.gov.cz/cs/ministerstvo/media/tiskove-zpravy/2026/snemovna-prehlasovala-senat-a-stvrdila-zavedeni-ee-65151)
- [BusinessInfo – EET 2.0, účtenka jen na vyžádání](https://www.businessinfo.cz/clanky/ministerstvo-financi-predstavuje-modernizovany-system-evidence-trzeb-eet-2-0/)
- [MF ČR – EET 2.0 představení](https://mf.gov.cz/cs/ministerstvo/media/tiskove-zpravy/2026/eet-2-0-ministerstvo-financi-predstavuje-moderni-a-62878)
- [Kurzy.cz – MPO navrhuje uzákonit elektronické účtenky](https://zpravy.kurzy.cz/768100-papirove-uctenky-na-ustupu-ministerstvo-prumyslu-navrhuje-uzakonit-elektronicke-a-digitalni-video/)
- [Novinky – vláda dala zelenou digitálním účtenkám](https://www.novinky.cz/clanek/ekonomika-usetri-se-tuny-papiru-vlada-dala-zelenou-digitalnim-uctenkam-40484930)
- [Svět Androida – Lidl Plus jen elektronická účtenka](https://www.svetandroida.cz/lidl-plus-aplikace-uctenky-tisk/)
- [Svět Androida – Kaufland digitální účtenky](https://www.svetandroida.cz/kaufland-aplikace-digitalni-uctenky/)
- [Mastercard – U.S. Bank a Ethoca digitální účtenky](https://www.mastercard.com/us/en/news-and-trends/press/2025/october/mastercard-and-u-s--bank-expands-subscription-management-for-cre.html)
- [Mastercard – Sicredi case study](https://www.mastercard.com/sea/en/news-and-trends/Insights/2026/how-sicredi-modernized-support-through-clearer-transactions-insights.html)
- [Mastercard – Ethoca Consumer Clarity](https://www.mastercard.com/global/en/business/cybersecurity-fraud-prevention/dispute-management/ethoca-consumer-clarity.html)
- [Mastercard Transaction Processing Rules](https://www.mastercard.us/content/dam/public/mastercardcom/na/global-site/documents/transaction-processing-rules.pdf)
- [TechCrunch – Barclays a Flux](https://techcrunch.com/2021/02/04/barclays-flux)
- [Finextra – Nordea digital receipts Finland](https://www.finextra.com/newsarticle/34647/nordea-goes-live-with-digital-receipts-in-finland/mobile)
- [IBS Intelligence – ReceiptHero a Eurocard](https://ibsintelligence.com/ibsi-news/receipthero-collaborates-with-eurocard-for-digital-receipt-rollout/)
- [PYMNTS – ReceiptHero s Visa a Mastercard](https://www.pymnts.com/digital-payments/2021/receipthero-partners-with-mastercard-visa-to-accelerate-digital-receipt-adoption/)
- [Erste Group – JV s Global Payments](https://www.erstegroup.com/en/news-media/press-releases/2015/07/27/joint-venture-merchant-payment-services-alias)
- [Seznam Zprávy – Global Payments Česko](https://www.seznamzpravy.cz/clanek/ekonomika-firmy-cesky-global-payments-expanduje-koupil-platebni-terminaly-v-chorvatsku-284152)
- [Monet+ Switchio ECR protokol](https://apidoc.comgate.cz/assets/files/POS_NEXGO_ECR_epa_app_EN_v6.15-ec9122eba1423cc6e5ce337a186a012b.pdf)
- [Bird & Bird – rozsudek Lindenapotheke](https://cm.twobirds.com/en/insights/2024/global/feeling-unwell-after-the-cjeus-lindenapotheke-decision)
- [Inside Privacy – pokuta ICO pre Easylife](https://www.insideprivacy.com/uncategorized/ico-fines-easylife-1-48-million-for-data-protection-and-e-marketing-violations/)
