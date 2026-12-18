# Byggplan: DunkAssist för macOS

## Målet

Bygga en riktig Mac-app, inte en webbsida, där detektorn kan läsa utvalda delar av skärmen och där en visuell makrobyggare kan använda detektorns resultat och utföra mus- och tangentbordsåtgärder. Skärmzoner, detektorsökningar och makron ska kunna sparas lokalt. Telefonnotiser är ett senare tillägg.

## Tolkning av underlaget

- **Ditt direkta önskemål:** planera bygget av DunkAssist för Mac med en detektor och en Scratch-liknande makrobyggare som kan köra makron.
- **De bifogade bilderna:** visuella exempel på namngivna sökrutor och detektortyper: text, färgmarkörer, könsfärg, enskilda värden och sex IV-värden. Bildtexterna är vägledning om funktionerna; de låser inte appens utseende eller exakta färgtoleranser.
- **Värderegler för IV:** sex positioner i bestämd ordning. Även om spelets IV-värden vanligtvis är 0–32 ska appen inte lägga en sådan gräns på inmatning eller sökning; alla heltal ska kunna anges. Reglerna ska kunna fråga efter exakt sekvens, jämn/udda-mönster och antal förekomster av ett värde, till exempel minst 5 förekomster av 31 bland 6.

## Rekommenderad teknik

Bygg först som en inbyggd macOS-app med SwiftUI för huvudyta och AppKit där Mac-specifika fönster, överlägg och interaktion kräver det. ScreenCaptureKit kan fånga en vald skärm, app eller ett fönster; Vision kan läsa text lokalt på datorn. Färg- och siffersökningar körs på de fångade bildrutorna. Makron sparas som strukturerade blockdata och körs av en separat körmotor.

Skärminspelningstillstånd krävs för skärmfångst. Mus- och tangentbordsstyrning samt globala kortkommandon behöver utformas kring macOS integritetsbehörigheter och få ett tydligt behörighetsflöde. Vi bestämmer lägsta macOS-version när vi vet vilken Mac appen ska stödja.

## Föreslagna byggsteg

### 1. Teknisk förstudie: skärm, OCR och inmatning

**Bygg:** ett litet native-prototypflöde som fångar en vald skärm eller ett fönster, läser text i en markerad ruta, visar pixelkoordinater och provar ett tydligt avgränsat mus-/tangentbordskommando. Kontrollera också hur överlägg och Retina-/flera-skärmar-koordinater fungerar.

**Klart när:** vi har bekräftat att skärmfångst och textigenkänning fungerar i de aktuella apparna, att koordinaterna stämmer och att macOS-behörigheter går att förklara och hantera i appen.

### 2. Funktionell basapp

**Bygg:** DunkAssist-fönster med vyer för Detektor, Makron och inställningar; start/paus/stopp-status; skapa, namnge, färgkoda, spara och återöppna skärmrutor; valbart genomskinligt överlägg; lokal lagring av profiler och makron.

**Klart när:** en användare kan skapa flera namngivna rutor, visa/dölja dem ovanpå andra appar och återuppta arbetet efter att appen stängts.

### 3. Funktionell detektor

Implementera detektorn i denna ordning:

1. Text i ruta, med matchning på exakt text och innehåller-text.
2. Stjärnmarkörer HA (grön), SH (röd), Perf (gul), där man kan välja en, två eller alla tre. Standard är träff på någon vald färg; det finns även ett val för att kräva alla valda. Könsmarkörer är Male (blå) och Female (rosa), valbara på samma sätt.
3. En fritt vald färg i en ruta, med färghjul och skärmpipett samt justerbar tolerans.
4. Ett specifikt heltal i en ruta, utan 0–32-gräns.
5. Sex värden i konfigurerad ordning: exakt sekvens, jämn/udda-mönster med J/U och villkor som ”minst 5 av 6 är 31”, utan någon 0–32-begränsning på inmatade värden.
6. Resultat med matchning/ingen matchning/osäkert, så ett svårläst värde inte behandlas som en säker träff.

**Klart när:** varje söktyp kan köras separat på en namngiven ruta och ger ett resultat som makron senare kan fråga efter.

### 4. Visuell makrobyggare

**Bygg:** drag-and-drop-block med tydliga in- och utgångar. Börja med sekvens, vänta, vänster-/högerklicka, flytta mus till koordinat med förhandsvisning, välj pixel med kortkommando, håll tangent i angiven tid och anropa detektorn. Lägg därefter till if/else, elif, and för kombinerade skanningsvillkor, loop och ”upprepa tills”. Lägg till sparade återanvändbara funktioner när grundblocken fungerar.

**Klart när:** användaren kan sätta ihop, namnge, spara och öppna ett makro utan att skriva kod; ogiltiga blockkombinationer visas innan körning.

### 5. Körmotor och detektor–makro-integration

**Bygg:** körning av block i ordning, resultatöverföring från detektor till villkor, paus/fortsätt med Ctrl+Shift+P, stopp med Ctrl+Shift+S, körlogg och tydlig status. Hantera stopp även när ett makro väntar eller upprepar sig. Lägg in skydd mot oavsiktliga evighetsloopar, till exempel maxvarv eller tidsgräns.

**Klart när:** ett makro kan reagera på en detektorträff, utföra de definierade inmatningarna och pausas eller stoppas omedelbart med kortkommandona.

### 6. Färdigställande och distribution

**Bygg:** finjustera skanningstakt och belastning, stöd för flera skärmar och skalning, felmeddelanden och behörighetsvägledning, export/import av profiler och makron, samt appsignering och paketering. Telefonnotiser läggs efter kärnfunktionerna; börja då med att välja kanal, exempelvis e-post eller en annan notifieringstjänst.

**Klart när:** appen går att installera och starta på den avsedda Macen, och kärnflödet från skärmzon till detektor till pausbart/stoppbart makro fungerar.

## Varför sex steg i stället för fyra

Dina fyra föreslagna steg är en bra grund. Jag delar upp dem så att den tekniska risken (skärmfångst, behörigheter och koordinater) provas först, och så att makrobyggaren skiljs från körmotorn. Det gör det lättare att se vad som behöver justeras om en skanningsregel eller ett block inte fungerar.

## Utanför första versionen

- Notiser till iPhone.
- Molnsynkronisering och delning av makron.
- Avancerad bildigenkänning utöver definierade rutor, färger och text.

## Byggstatus

Den native-appen har nu livebild från hela vald skärm eller en separat liveförhandsvisning per vald app. Appfångst använder separata strömmar, så varje vald app får en egen panel. Bilden uppdateras upp till tre gånger per sekund. Sökrutor är knutna till skärm eller app, och förhandsvisningarna visar sina rutor även när en annan källa är vald. Varje ruta har egna inställningar för söktyp och sökvärden, eget sökresultat, fritt färghjul, redigering/ommålning och av/på-läge. Förhandsvisningen kan zoomas upp till 4×, panoreras med höger musknapp och zoomas med höger musknapp plus rullning. Rutorna ligger kvar under den aktuella appsessionen.

Detektorn har text, HA/SH/Perf, Male/Female, fritt färgval med färghjul/pipett, obegränsad siffersökning samt sexvärdesregler för exakt följd, J/U och antal. De inbyggda färgmarkörerna använder samma ljusstyrke-, mättnads-, nyans- och kanalfilter samt rutyte-tröskel som den tidigare screenaren. OCR-observationer grupperas i rader och sorteras vänster–höger. Xcode-bygget fungerar för macOS 15 på både Apple Silicon och Intel.

Detektorsökningen körs när man trycker på respektive ruts **Sök**-knapp; endast bildförhandsvisningen uppdateras automatiskt. Makrobyggaren har nu en öppen, prickad arbetsyta i Scratch-stil med färgade dragbara block och block som kan släppas in i IF- och upprepningssektioner. Villkorsbyggaren innehåller skanning, IF, ELIF, AND och ELSE. Upprepning stöder antal varv, **Upprepa tills** och **Upprepa för evigt**. Block kan kopieras. Musposition kan väljas från användarens aktuella pekare; blocket sparar skärm och relativ position. När **Kör** trycks öppnas en flytande startpanel där makrot startas separat. Ctrl+Shift+P pausar/fortsätter och Ctrl+Shift+S stoppar även när en annan app är aktiv. Makron kan namnges och sparas lokalt. Mus- och tangentbordsinmatning kräver macOS Hjälpmedelsbehörighet.

Makrobyggaren har nu även återanvändbara egna funktioner, flera startsaker, nästlade uttrycksfack och lokala undo/redo-historiker. Blockflöden kan fortfarande behöva finjusteras efter praktisk användning. Rutorna sparas inte mellan appstarter. Automatisk detektorskanning och överlägg ovanpå andra appar återstår. Appfångst, positionering över flera skärmar och körning bör provas med användarens riktiga fönster och behörigheter.

Mus- och tangentbordsblock har valbar fördröjning efter varje åtgärd. En sparad global standard (0 ms från början, ms/s) används automatiskt för nya block, medan befintliga block behåller sin egen inställning. Vänta accepterar millisekunder. Kodvyn kan zoomas med skrollhjulet eller zoomknapparna och panoreras genom att hålla höger musknapp och dra. Mus- och tangenthandlingar skiljs åt med blå färgnyanser.

Startsaker kan flyttas fritt runt den stora kodytan och positionerna sparas med makrot. Kommentarsblock visar valfri text med justerbar färg och storlek. Ljudblock spelar macOS-ljud eller en vald MP3-fil. `Upprepa tills tangent trycks` kan avbrytas med vald fysisk tangent eller `OVERLAY`; `Overlayknapp` öppnar en flytande knapp ovanpå andra appar. Körmotorn markerar aktivt block och aktiva loopar och kan visa numrerad körlogg. Huvudmenyn kan fällas ihop och kodytan/inställningspanelen kan storleksändras. Musklick och tangenttryck kan upprepas med valbart antal och mellanrum. Musrörelser interpoleras från den aktuella Core Graphics-positionen så att de börjar där pekaren senast befann sig.

## Officiell teknisk referens

- [Apple: ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit)
- [Apple: Capturing screen content in macOS](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos)
- [Apple: Recognizing text in images with Vision](https://developer.apple.com/documentation/vision/recognizing-text-in-images)
- [Apple: AppKit](https://developer.apple.com/documentation/appkit)
- [Apple: Automating the user interface on Mac](https://developer.apple.com/library/archive/documentation/LanguagesUtilities/Conceptual/MacAutomationScriptingGuide/AutomatetheUserInterface.html)

## Makrobyggarens arkitektur

Makrobyggaren är nu en native SwiftUI/AppKit-arbetsyta med tre paneler. `MacroScript` lagrar en starttyp (Kör-knapp, globalt kortkommando eller meddelande) och en egen ordnad blockstapel. Flera skript kan finnas samtidigt. `SavedMacro` lagrar skripten och återanvändbara funktioner och läser även äldre sparade projekt med en enda blocklista.

`MacroBlock` är en Codable-nod med UUID, typ, redigerbara strängvärden, namngivna uttrycksfack, vanliga underblock, ELSE-underblock och ELIF-grenar. `Upprepa tills`, `Vänta tills` och `Om` tar sitt villkor från ett uttrycksblock som släpps i facket; de är inte hårdkodade till en detektorträff. Operatorer kan nästlas med skanningar, värden och variabler.

`MacroEditorStore` hanterar sparning, ångra/gör om, kopiering, borttagning och säker flytt i trädet. Palettblock skapar nya instanser. Kopiering gör nya UUID:n även för alla nästlade noder. Flytt kontrollerar om målet accepterar uttryck eller kommandon och stoppar cirkulär nästling innan trädet ändras. `MacroRunner` kör staplar asynkront och delar global paus/stopp mellan skript.

### Lägga till ett block

1. Lägg till blocktypen och dess kategori, ikon och uttrycksfack i `MacroBlockKind`.
2. Lägg till startvärden i `MacroBlock.init(kind:)`.
3. Lägg till redigeringskontroller i `MacroBuilderView.blockInspector`.
4. Lägg till körning i `MacroRunner.execute` för kommandon eller i `evaluate`/`value` för uttryck.
5. För ett nytt block med underfack: rendera facken i `MacroBlockCard` och lägg till dess trädmål i `MacroContainer`/`MacroEditorStore.insert` så dragning och ångra/gör om förblir säkra.
