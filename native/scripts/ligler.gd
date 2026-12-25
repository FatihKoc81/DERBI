class_name Ligler
## Ülkeler, ligler ve kulüpler: TEK VERİ KAYNAĞI. Listeler 25 Aralık 2026'da bakılan 2026-27 sezonudur
## (takvim yılıyla oynanan liglerde 2026 sezonu). Kaynaklar: docs/LIGLER.md.
## Yalnız kulüp adı, şehir ve renk var: gerçek arma, sponsor, forma markası ve futbolcu adı YOKTUR (arma ve kadro oyunun kendi üretimi).
##
## GERCEK = false yapılınca gerçek kulüplerin hepsi listeden çıkar, yalnız oyunun 16 uydurma kulübü kalır (Play sürümü için).
##
## Satır: Ad|KISA|Şehir|güç|iç saha[|deplasman]
## Forma 5 harf: ana renk, ikinci renk, desen (Teams.gd'deki 0-7), şort, çorap. Deplasman yazılmazsa renklerden türetilir.

const GERCEK := true

const RENK := {
	"B": Color(0.95, 0.95, 0.94), "S": Color(0.06, 0.06, 0.07), "K": Color(0.78, 0.05, 0.08), "M": Color(0.05, 0.24, 0.68),
	"L": Color(0.04, 0.08, 0.27), "Y": Color(0.03, 0.44, 0.19), "D": Color(0.02, 0.24, 0.13), "A": Color(0.98, 0.79, 0.07),
	"O": Color(0.96, 0.43, 0.05), "C": Color(0.42, 0.7, 0.93), "R": Color(0.42, 0.04, 0.13), "P": Color(0.33, 0.12, 0.5),
	"G": Color(0.62, 0.64, 0.68), "T": Color(0.05, 0.62, 0.66), "E": Color(0.95, 0.55, 0.7), "N": Color(0.76, 0.6, 0.26),
	"V": Color(0.32, 0.17, 0.08), "H": Color(0.62, 0.85, 0.16),
}

## [kod, ad, bayrak çizimi, ad havuzu, [[lig, kulüpler], ...]]
## Bayrak: "y:" yatay, "d:" dikey şeritler, "h:" haç (zemin, haç[, iç haç]), "s:" düz zemin + tek simge (UiArt.bayrak)
const ULKELER := [
["TR", "Türkiye", "s:TR", "TR", [["Süper Lig", """
Alanyaspor|ALA|Alanya|72|OY6OO|BO5BB
Amed SF|AMD|Diyarbakır|76|YK6BY|BY5BB
Başakşehir|BFK|İstanbul|77|OL5LO|LO5LL
Beşiktaş|BJK|İstanbul|82|BS5SB|SB6SS
Çorum FK|ÇOR|Çorum|71|KS6SK|BK5BB
Erzurumspor FK|ERZ|Erzurum|71|ML3MM|BM5BB
Eyüpspor|EYP|İstanbul|68|PA6PP|BP5BB
Fenerbahçe|FB|İstanbul|83|LA6BL|AL5LA
Galatasaray|GS|İstanbul|86|AK3KA|SK5SS
Gaziantep FK|GFK|Gaziantep|69|KS6SK|BK5BB
Gençlerbirliği|GEN|Ankara|72|KS3SK|BK5BB
Göztepe|GÖZ|İzmir|75|AK6KA|BK5BB
Kasımpaşa|KAS|İstanbul|74|LB5LL|BL5BB
Kocaelispor|KOC|Kocaeli|75|YS6SY|BY5BB
Konyaspor|KON|Konya|73|YB6BY|BY5BB
Rizespor|RİZ|Rize|74|YM6YY|BM5BB
Samsunspor|SAM|Samsun|74|KB5BK|BK5KB
Trabzonspor|TS|Trabzon|81|RC6RR|BR5BB
"""], ["1. Lig", """
Antalyaspor|ANT|Antalya|70|KB6BK|BK5BB
Bandırmaspor|BAN|Balıkesir|66|RB6BR|BR5BB
Batman Petrolspor|BAT|Batman|68|KB6BK|SK5SS
Bodrum FK|BOD|Muğla|69|YB6BY|BY5BB
Boluspor|BOL|Bolu|61|KB6KK|BK5BB
Bursaspor|BUR|Bursa|72|YB6BY|BY5YB
Erokspor|ERO|İstanbul|68|AS6SA|BS5BB
Fatih Karagümrük|FKG|İstanbul|69|KS6SS|BK5BB
Iğdır FK|IĞD|Iğdır|70|YB5YY|BY5BB
İstanbulspor|İST|İstanbul|64|AS6SS|SA5SS
Kayserispor|KAY|Kayseri|71|AK6KA|BK5BB
Keçiörengücü|KEÇ|Ankara|67|PB5PP|BP5BB
Manisa FK|MAN|Manisa|66|SB6SS|BS5BB
Mardin 1969|MRD|Mardin|67|KL6LL|BL5BB
Muğlaspor|MUĞ|Muğla|67|YB6YY|BY5BB
Pendikspor|PEN|İstanbul|65|KB6BK|BK5BB
Sarıyer|SAR|İstanbul|66|BL6LB|LB5LL
Sivasspor|SİV|Sivas|66|KB6KK|BK5BB
Ümraniyespor|ÜMR|İstanbul|66|KB5KK|BK5BB
Vanspor FK|VAN|Van|65|KS6SK|BK5BB
"""]]],
["EN", "İngiltere", "h:BK", "EN", [["Premier League", """
Arsenal|ARS|Londra|89|KB0BK|AL5LA
Aston Villa|AVL|Birmingham|82|RC5BC|BR5BB
Bournemouth|BOU|Bournemouth|79|KS6SS|BK5BB
Brentford|BRE|Londra|79|KB6SS|BS5BB
Brighton|BHA|Brighton|81|MB6BM|AS5SA
Chelsea|CHE|Londra|83|MB0MB|BM5BB
Coventry City|COV|Coventry|75|CL0CC|LC5LL
Crystal Palace|CRY|Londra|78|MK6MM|BM5BB
Everton|EVE|Liverpool|78|MB0BB|BM5SB
Fulham|FUL|Londra|77|BS0SB|SB5SS
Hull City|HUL|Hull|74|OS6SO|BO5BB
Ipswich Town|IPS|Ipswich|74|MB0BM|BM5BB
Leeds United|LEE|Leeds|78|BA0BB|LA5LL
Liverpool|LIV|Liverpool|86|KK0KK|BK5SB
Manchester City|MCI|Manchester|87|CB0BC|SC5SS
Manchester United|MUN|Manchester|81|KS0BS|BS5SB
Newcastle United|NEW|Newcastle|81|SB6SS|YB5BY
Nottingham Forest|NFO|Nottingham|78|KB0BK|BK5BB
Sunderland|SUN|Sunderland|77|KB6SS|BS5BB
Tottenham|TOT|Londra|80|BL0LB|LB0LL
"""], ["Championship", """
Birmingham City|BIR|Birmingham|72|MB0BM|BM5BB
Blackburn Rovers|BLB|Blackburn|69|MB3BM|KS3SK
Bolton Wanderers|BOL|Bolton|69|BL0LB|LB5LL
Bristol City|BRC|Bristol|71|KB0BK|BK5BB
Burnley|BUR|Burnley|74|RC5BR|BR5BB
Cardiff City|CAR|Cardiff|70|MB0BM|BM5BB
Charlton Athletic|CHA|Londra|69|KB0BK|BK5BB
Derby County|DER|Derby|71|BS0SB|SB5SS
Lincoln City|LIN|Lincoln|68|KB6SK|BK5BB
Middlesbrough|MID|Middlesbrough|74|KB5KK|BK5BB
Millwall|MIL|Londra|72|LB0BL|BL5BB
Norwich City|NOR|Norwich|72|AY0YA|BY5BB
Portsmouth|POR|Portsmouth|69|MB0BK|BM5BB
Preston North End|PNE|Preston|70|BL0LB|LB5LL
Queens Park Rangers|QPR|Londra|70|MB2BB|KS6SK
Sheffield United|SHU|Sheffield|73|KB6SK|BK5BB
Southampton|SOU|Southampton|74|KB6SK|BK5BB
Stoke City|STK|Stoke|71|KB6BK|BK5BB
Swansea City|SWA|Swansea|70|BS0BB|SB5SS
Watford|WAT|Watford|71|AS6SA|BS5BB
West Bromwich|WBA|West Bromwich|72|LB6BL|YA6YY
West Ham United|WHU|Londra|76|RC5BB|BR5BB
Wolverhampton|WOL|Wolverhampton|75|OS0SO|BO5BB
Wrexham|WRE|Wrexham|72|KB0BK|BK5BB
"""]]],
["ES", "İspanya", "y:KAAK", "ES", [["La Liga", """
Alavés|ALV|Vitoria|76|MB6MB|BM5BB
Athletic Bilbao|ATH|Bilbao|81|KB6SS|BS5BB
Atlético Madrid|ATM|Madrid|85|KB6MK|LK5LL
Barcelona|BAR|Barselona|89|MR6LL|AM5AA
Celta Vigo|CEL|Vigo|77|CB0BC|BC5BB
Deportivo A Coruña|DEP|A Coruña|76|MB6MM|BM5BB
Elche|ELC|Elche|74|BY5BB|YB5YY
Espanyol|ESP|Barselona|77|MB6MM|BM5BB
Getafe|GET|Getafe|76|MB0MM|KB5KK
Levante|LEV|Valensiya|74|MR6MM|BM5BB
Málaga|MLG|Málaga|72|CB6BC|LC5LL
Osasuna|OSA|Pamplona|77|KL0LL|BL5BB
Racing Santander|RAC|Santander|76|BY0SS|YB5YY
Rayo Vallecano|RAY|Madrid|77|BK4BB|SK4SS
Real Betis|BET|Sevilla|81|YB6BY|BY5BB
Real Madrid|RMA|Madrid|89|BP0BB|LB5LL
Real Sociedad|RSO|San Sebastián|79|MB6BM|BM5BB
Sevilla|SEV|Sevilla|79|BK0BB|KB5KK
Valencia|VAL|Valensiya|77|BS0SB|OS5OO
Villarreal|VIL|Villarreal|82|AM0AA|LA5LL
"""]]],
["IT", "İtalya", "d:YBK", "IT", [["Serie A", """
AC Milan|MIL|Milano|84|KS6SS|BK5BB
Atalanta|ATA|Bergamo|82|MS6SS|BM5BB
Bologna|BOL|Bologna|81|KM6BM|BK5BB
Cagliari|CAG|Cagliari|75|KM3MM|BK5BB
Como|COM|Como|81|MB0MM|BM5BB
Fiorentina|FIO|Floransa|79|PB0PP|BP5BB
Frosinone|FRO|Frosinone|73|AM0MA|BM5BB
Genoa|GEN|Cenova|76|KL3LK|BK5BB
Inter|INT|Milano|87|MS6SS|BM5BB
Juventus|JUV|Torino|85|BS6BB|ES5SS
Lazio|LAZ|Roma|80|CB0BB|LC5LL
Lecce|LEC|Lecce|74|AK6MM|BK5BB
Monza|MON|Monza|74|KB5KK|BK5BB
Napoli|NAP|Napoli|86|CB0BC|BC5BB
Parma|PAR|Parma|75|BS5BB|AM6MA
Roma|ROM|Roma|84|RO5RR|BR5BB
Sassuolo|SAS|Sassuolo|76|YS6SS|BY5BB
Torino|TOR|Torino|77|RB0BR|BR5BB
Udinese|UDI|Udine|77|BS6SB|AM5AA
Venezia|VEN|Venedik|74|SO5SS|BO5BB
"""]]],
["DE", "Almanya", "y:SKA", "DE", [["Bundesliga", """
Augsburg|AUG|Augsburg|77|BK5BB|KY5KK
Bayer Leverkusen|B04|Leverkusen|85|KS3SK|SK5SS
Bayern Münih|BAY|Münih|89|KB0KK|BK5BB
Borussia Dortmund|BVB|Dortmund|85|AS0SA|SA5SS
Borussia M'gladbach|BMG|Mönchengladbach|77|BY5BB|SY5SS
Eintracht Frankfurt|SGE|Frankfurt|81|SK6SS|BS5BB
Elversberg|ELV|Spiesen-Elversberg|74|BS5SB|SB5SS
Freiburg|SCF|Freiburg|81|KB0BK|BS5SB
Hamburg|HSV|Hamburg|77|BM5KM|LB5LL
Hoffenheim|TSG|Sinsheim|79|MB0MM|BM5BB
Köln|KÖL|Köln|77|BK5BB|KB5KK
Mainz 05|M05|Mainz|77|KB5KK|BK5BB
Paderborn|SCP|Paderborn|73|MS6SM|BM5BB
RB Leipzig|RBL|Leipzig|83|BK5KB|LK5LL
Schalke 04|S04|Gelsenkirchen|76|MB0BM|BM5BB
Stuttgart|VFB|Stuttgart|82|BK5BB|KB5KK
Union Berlin|FCU|Berlin|77|KB5KK|BK5BB
Werder Bremen|SVW|Bremen|78|YB5BY|BY5BB
"""]]],
["FR", "Fransa", "d:MBK", "FR", [["Ligue 1", """
Angers|ANG|Angers|73|BS6SB|SB5SS
Auxerre|AUX|Auxerre|74|BM0BB|MB5MM
Brest|BRE|Brest|76|KB0KK|BK5BB
Le Havre|HAC|Le Havre|73|CL3LL|BC5BB
Le Mans|LEM|Le Mans|71|KA6KK|BK5BB
Lens|LEN|Lens|82|KA6SK|SA5SS
Lille|LIL|Lille|81|KL5LK|BK5BB
Lorient|LOR|Lorient|75|OS5SO|BO5BB
Lyon|LYO|Lyon|81|BM7BB|LK5LL
Marsilya|MAR|Marsilya|83|BC0BB|MC5MM
Monaco|MON|Monako|81|KB4BK|SK5SS
Nice|NIC|Nice|78|KS6SS|BK5BB
Paris FC|PFC|Paris|77|LC5LL|BL5BB
Paris Saint-Germain|PSG|Paris|90|LK5LL|BL5BB
Rennes|REN|Rennes|80|KS0SS|BK5BB
Strasbourg|STR|Strazburg|80|MB0BM|BM5BB
Toulouse|TOU|Toulouse|77|PB4PP|BP5BB
Troyes|TRO|Troyes|72|MB0BM|BM5BB
"""]]],
["PT", "Portekiz", "s:PT", "PT", [["Liga Portugal", """
Académico de Viseu|ACV|Viseu|67|SB0SS|BS5BB
Alverca|ALV|Alverca|69|KM3MK|BK5BB
Arouca|ARO|Arouca|71|AM0MA|MA5MM
Benfica|BEN|Lizbon|85|KB0BK|SK5SS
Braga|BRA|Braga|80|KB5BK|BK5BB
Casa Pia|CAS|Lizbon|69|SB0SS|BS5BB
Estoril Praia|EST|Estoril|71|AM0MA|BM5BB
Estrela da Amadora|EAM|Amadora|69|KY6YK|BY5BB
Famalicão|FAM|Famalicão|74|BM0MB|MB5MM
Gil Vicente|GIL|Barcelos|73|KM5MK|BK5BB
Marítimo|MTM|Funchal|69|KY6YK|BK5BB
Moreirense|MOR|Moreira de Cónegos|71|YB6BY|BY5BB
Nacional|NAC|Funchal|69|SB6SS|BS5BB
Porto|FCP|Porto|85|MB6MB|LM5LL
Rio Ave|RIO|Vila do Conde|71|YB6BY|BY5BB
Santa Clara|STC|Ponta Delgada|71|KB0BK|BK5BB
Sporting|SCP|Lizbon|85|YB2SY|SY5SS
Vitória Guimarães|VSC|Guimarães|75|BS0BB|SB5SS
"""]]],
["NL", "Hollanda", "y:KBM", "NL", [["Eredivisie", """
ADO Den Haag|ADO|Lahey|69|YA6YY|BY5BB
Ajax|AJA|Amsterdam|81|BK6BB|LK5LL
AZ Alkmaar|AZ|Alkmaar|78|KB0BB|BK5BB
Cambuur|CAM|Leeuwarden|67|AM0MA|MA5MM
Excelsior|EXC|Rotterdam|68|SK3SS|BK5BB
Feyenoord|FEY|Rotterdam|81|KB3SS|SY5SS
Fortuna Sittard|FOR|Sittard|70|AY5YA|BY5BB
Go Ahead Eagles|GAE|Deventer|72|KA5KK|BK5BB
Groningen|GRO|Groningen|73|BY6BB|SY5SS
Heerenveen|HEE|Heerenveen|73|MB6BM|BM5BB
NEC Nijmegen|NEC|Nijmegen|76|KY5SK|BK5BB
PEC Zwolle|PEC|Zwolle|69|MB5BM|BM5BB
PSV Eindhoven|PSV|Eindhoven|84|KB6SB|SK5SS
Sparta Rotterdam|SPA|Rotterdam|71|KB6SS|BK5BB
Telstar|TEL|Velsen|67|BS5SB|SB5SS
Twente|TWE|Enschede|77|KB0KK|BK5BB
Utrecht|UTR|Utrecht|76|BK4BB|LK5LL
Willem II|WII|Tilburg|67|KB6MB|LB5LL
"""]]],
["BE", "Belçika", "d:SAK", "FR", [["Pro League", """
Anderlecht|AND|Brüksel|78|PB0BP|BP5BB
Antwerp|ANT|Anvers|75|KB5BK|SK5SS
Beveren|BEV|Beveren|67|AM0MA|BM5BB
Cercle Brugge|CER|Brugge|71|YS6SS|BY5BB
Charleroi|CHA|Charleroi|73|SB6SS|BS5BB
Club Brugge|CLB|Brugge|82|MS6SS|BM5BB
Genk|GNK|Genk|78|MB0MM|BM5BB
Gent|GNT|Gent|76|MB0MM|BM5BB
Kortrijk|KOR|Kortrijk|67|KB0BK|BK5BB
La Louvière|LOU|La Louvière|68|YB5YY|BY5BB
Lommel|LOM|Lommel|66|YB5YY|BY5BB
Mechelen|MEC|Mechelen|72|AK6SA|BK5BB
OH Leuven|OHL|Leuven|71|BS5BB|KB5KK
Sint-Truiden|STV|Sint-Truiden|74|AM5MA|MA5MM
Standard Liège|STA|Liège|73|KB0KK|BK5BB
Union SG|USG|Brüksel|82|AM0MA|LA5LL
Westerlo|WES|Westerlo|71|AM5MA|MA5MM
Zulte Waregem|ZUL|Waregem|69|KY5YK|BK5BB
"""]]],
["SC", "İskoçya", "s:SC", "EN", [["Premiership", """
Aberdeen|ABE|Aberdeen|71|KB0KK|BK5BB
Celtic|CEL|Glasgow|79|YB2BB|SY5SS
Dundee|DUN|Dundee|67|LB5BL|BL5BB
Dundee United|DUU|Dundee|69|OS0SO|BO5BB
Falkirk|FAL|Falkirk|68|LB5BL|BL5BB
Hearts|HEA|Edinburgh|76|RB0BR|BR5BB
Hibernian|HIB|Edinburgh|71|YB0BY|BY5BB
Kilmarnock|KIL|Kilmarnock|67|MB6BM|BM5BB
Motherwell|MOT|Motherwell|71|NR5RN|BR5BB
Rangers|RAN|Glasgow|78|MB0BS|BM5BB
St Johnstone|STJ|Perth|66|MB0BM|BM5BB
St Mirren|STM|Paisley|66|SB6BS|KB5KK
"""]]],
["AT", "Avusturya", "y:KBK", "DE", [["Bundesliga", """
Austria Lustenau|LUS|Lustenau|65|YB5BY|BY5BB
Austria Wien|FAK|Viyana|74|PB0BP|BP5BB
Grazer AK|GAK|Graz|68|KB0KK|BK5BB
LASK|LAS|Linz|75|SB6SS|BS5BB
Rapid Wien|RAP|Viyana|75|YB0YY|BY5BB
RB Salzburg|SAL|Salzburg|79|BK5KB|LK5LL
Rheindorf Altach|ALT|Altach|68|SA5SS|BS5BB
SV Ried|RIE|Ried|68|SY6SS|BY5BB
Sturm Graz|STU|Graz|77|SB0SS|BS5BB
TSV Hartberg|HAR|Hartberg|70|MB0MM|BM5BB
Wolfsberger AC|WAC|Wolfsberg|71|BS0SB|SB5SS
WSG Tirol|WSG|Innsbruck|68|YB0YY|BY5BB
"""]]],
["CH", "İsviçre", "s:CH", "DE", [["Super League", """
Basel|BAS|Basel|77|KM3MM|BK5BB
Grasshopper|GCZ|Zürih|70|MB3BM|BM5BB
Lausanne-Sport|LAU|Lozan|72|MB0MM|BM5BB
Lugano|LUG|Lugano|74|SB0SS|BS5BB
Luzern|LUZ|Luzern|72|MB0BM|BM5BB
Servette|SER|Cenevre|73|RB0BR|BR5BB
Sion|SIO|Sion|72|BK3BB|KB5KK
St. Gallen|STG|St. Gallen|75|YB0BY|BY5BB
Thun|THU|Thun|75|KB0BK|BK5BB
Vaduz|VAD|Vaduz|66|KB0KK|BK5BB
Young Boys|YB|Bern|77|AS0SA|SA5SS
Zürich|FCZ|Zürih|72|BM5BB|MB5MM
"""]]],
["GR", "Yunanistan", "s:GR", "GR", [["Süper Lig", """
AEK Atina|AEK|Atina|79|AS0SA|SA5SS
AE Kifisia|KIF|Atina|68|BM5MB|LB5LL
Aris|ARI|Selanik|73|AS0SA|SA5SS
Asteras Tripolis|AST|Tripoli|68|AM0MA|MA5MM
Atromitos|ATR|Atina|69|MB0MM|BM5BB
Iraklis|IRA|Selanik|67|MB6BM|BM5BB
Kalamata|KAL|Kalamata|66|SB6SS|BS5BB
Levadiakos|LEV|Livadeia|71|YM3YY|BY5BB
OFI|OFI|Kandiye|70|BS5SB|SB5SS
Olympiakos|OLY|Pire|82|KB6BK|SK5SS
Panathinaikos|PAO|Atina|78|YB0BY|BY5BB
Panetolikos|PAN|Agrinio|68|AM6MA|BM5BB
PAOK|PAOK|Selanik|79|SB6SS|BS5BB
Volos|VOL|Volos|69|CK5CC|BC5BB
"""]]],
["DK", "Danimarka", "h:KB", "NO", [["Superliga", """
AGF Aarhus|AGF|Aarhus|75|BM0MB|MB5MM
Brøndby|BIF|Brøndby|74|AM0MA|MA5MM
FC Kopenhag|FCK|Kopenhag|78|BM0BB|MB5MM
Horsens|HOR|Horsens|67|AS0SA|BS5BB
Lyngby|LYN|Lyngby|67|MB0MM|BM5BB
Midtjylland|FCM|Herning|80|SK5SS|BK5BB
Nordsjælland|FCN|Farum|74|KA5KK|BK5BB
OB Odense|OB|Odense|71|MB6BM|BM5BB
Randers|RFC|Randers|70|MB0MM|BM5BB
Silkeborg|SIF|Silkeborg|70|KB0BK|BK5BB
Sønderjyske|SJE|Haderslev|69|CB0BC|LC5LL
Viborg|VFF|Viborg|71|YB0YY|BY5BB
"""]]],
["NO", "Norveç", "h:KBL", "NO", [["Eliteserien", """
Aalesund|AAF|Ålesund|67|OM5MO|BO5BB
Bodø/Glimt|BOD|Bodø|81|AS0AA|SA5SS
Brann|BRA|Bergen|75|KB0BK|BK5BB
Fredrikstad|FFK|Fredrikstad|70|KB0BK|BK5BB
HamKam|HAM|Hamar|69|YB6BY|BY5BB
KFUM Oslo|KFU|Oslo|68|KB5KK|BK5BB
Kristiansund|KBK|Kristiansund|67|LB0LL|BL5BB
Lillestrøm|LSK|Lillestrøm|72|AS0SA|SA5SS
Molde|MOL|Molde|74|MB0BM|BM5BB
Rosenborg|RBK|Trondheim|73|BS0SB|SB5SS
Sandefjord|SAN|Sandefjord|70|MB5MM|BM5BB
Sarpsborg 08|S08|Sarpsborg|70|MB0BM|BM5BB
Start|STA|Kristiansand|66|AS0SA|BS5BB
Tromsø|TIL|Tromsø|74|KB6BK|BK5BB
Viking|VIK|Stavanger|76|LB0BL|BL5BB
Vålerenga|VIF|Oslo|72|MK5BM|BM5BB
"""]]],
["SE", "İsveç", "h:MA", "NO", [["Allsvenskan", """
AIK|AIK|Stockholm|73|SA0BS|BS5SB
Brommapojkarna|BP|Stockholm|68|KS3SK|BK5BB
Degerfors|DEG|Degerfors|66|KB0BK|BK5BB
Djurgården|DIF|Stockholm|74|CL6LC|KL5LK
Elfsborg|ELF|Borås|73|AS0SA|SA5SS
GAIS|GAI|Göteborg|71|YS6BY|BY5BB
Halmstad|HBK|Halmstad|67|MB0BM|BM5BB
Hammarby|HAM|Stockholm|75|YB6BY|BY5BB
Häcken|HÄC|Göteborg|73|AS6SA|BS5BB
IFK Göteborg|IFK|Göteborg|73|MB6MB|BM5BB
Kalmar|KFF|Kalmar|68|KB0KK|BK5BB
Malmö|MFF|Malmö|76|CB0BC|LC5LL
Mjällby|MJÄ|Hällevik|75|AS5SA|SA5SS
Sirius|SIR|Uppsala|73|MS6SS|BM5BB
Västerås SK|VSK|Västerås|67|YB6BY|BY5BB
Örgryte|ÖIS|Göteborg|66|KM5MK|BK5BB
"""]]],
["PL", "Polonya", "y:BK", "PL", [["Ekstraklasa", """
Cracovia|CRA|Krakov|72|KB6KB|BK5BB
GKS Katowice|KAT|Katowice|71|AS6SA|BS5BB
Górnik Zabrze|GÓR|Zabrze|74|BM5MK|MB5MM
Jagiellonia|JAG|Białystok|76|AK6KA|BK5BB
Korona Kielce|KKI|Kielce|71|AK6KA|BK5BB
Lech Poznań|LPO|Poznań|77|MB0BM|BM5BB
Legia Varşova|LEG|Varşova|75|BY5BB|YB5YY
Motor Lublin|MLU|Lublin|71|AM5BM|BM5BB
Piast Gliwice|PIA|Gliwice|71|MK6KM|BM5BB
Pogoń Szczecin|POG|Szczecin|73|LR3LL|BL5BB
Radomiak|RAD|Radom|71|YB0YY|BY5BB
Raków|RCZ|Częstochowa|76|KM5KK|BK5BB
Śląsk Wrocław|ŚLĄ|Wrocław|70|YB5YY|BY5BB
Widzew Łódź|WID|Łódź|73|KB0BK|BK5BB
Wieczysta|WIE|Krakov|70|AS0SA|BS5BB
Wisła Kraków|WKR|Krakov|73|KB0BK|BK5BB
Wisła Płock|WPŁ|Płock|71|MB6MM|BM5BB
Zagłębie Lubin|ZAG|Lubin|72|OB5BO|BO5BB
"""]]],
["CZ", "Çekya", "s:CZ", "CZ", [["1. Lig", """
Artis Brno|ART|Brno|66|KB5BK|BK5BB
Baník Ostrava|OST|Ostrava|73|MB0BM|BM5BB
Bohemians 1905|BOH|Prag|68|YB6BY|BY5BB
Hradec Králové|HRA|Hradec Králové|71|SB6SS|BS5BB
Jablonec|JAB|Jablonec|72|YB6BY|BY5BB
Mladá Boleslav|MBO|Mladá Boleslav|70|MB5BM|BM5BB
Pardubice|PCE|Pardubice|68|KB5BK|BK5BB
Sigma Olomouc|SIG|Olomouc|72|MB0BM|BM5BB
Slavia Prag|SLA|Prag|80|KB3BB|SK5SS
Slovan Liberec|LIB|Liberec|72|MB5BM|BM5BB
Slovácko|SLO|Uherské Hradiště|70|MB6BM|BM5BB
Sparta Prag|SPA|Prag|79|RB0BS|BR5BB
Teplice|TEP|Teplice|69|AM0MA|BM5BB
Viktoria Plzeň|PLZ|Plzeň|78|KM6MM|BK5BB
Zbrojovka Brno|ZBR|Brno|68|KB0BK|BK5BB
Zlín|ZLN|Zlín|68|AM0MA|BM5BB
"""]]],
["HR", "Hırvatistan", "s:HR", "SR", [["1. HNL", """
Dinamo Zagreb|DIN|Zagreb|79|MB0MM|BM5BB
Gorica|GOR|Velika Gorica|68|KS5SK|BK5BB
Hajduk Split|HAJ|Split|75|BM0MM|MK6MM
Istra 1961|IST|Pula|69|YA5YY|BY5BB
Lokomotiva Zagreb|LOK|Zagreb|69|MB5MM|BM5BB
Osijek|OSI|Osijek|71|BM5BB|MB5MM
Rijeka|RIJ|Rijeka|75|BM0BB|MB5MM
Rudeš|RUD|Zagreb|63|MA5MM|BM5BB
Slaven Belupo|SLB|Koprivnica|68|MB5BM|BM5BB
Varaždin|VAR|Varaždin|69|LB5LL|BL5BB
"""]]],
["RS", "Sırbistan", "s:RS", "SR", [["SüperLiga", """
Čukarički|ČUK|Belgrad|69|SB6SS|BS5BB
IMT|IMT|Belgrad|67|KB5KK|BK5BB
Kızılyıldız|CZV|Belgrad|80|KB6BB|LK5LL
Mačva Šabac|MAČ|Šabac|64|KS6SK|BK5BB
Mladost Lučani|MLA|Lučani|66|MB0MM|BM5BB
Novi Pazar|NPZ|Novi Pazar|70|MB6BM|BM5BB
OFK Beograd|OFK|Belgrad|69|MB6BM|BM5BB
Partizan|PAR|Belgrad|75|SB6SS|BS5BB
Radnički 1923|RAD|Kragujevac|69|KB0BK|BK5BB
Radnički Niš|NİŠ|Niš|68|KB5BK|BK5BB
Radnik Surdulica|SUR|Surdulica|66|YB5YY|BY5BB
Vojvodina|VOJ|Novi Sad|73|KB3BB|BK5BB
Zemun|ZEM|Belgrad|64|MB5BM|BM5BB
Železničar Pančevo|ŽEL|Pančevo|68|MS5MM|BM5BB
"""]]],
["RO", "Romanya", "d:MAK", "RO", [["Süper Lig", """
Argeș Pitești|ARG|Pitești|70|PB5PP|BP5BB
Botoșani|BOT|Botoșani|70|KM5KK|BM5BB
CFR Cluj|CFR|Kaloşvar|75|RB0BR|BR5BB
Corvinul Hunedoara|COR|Hunedoara|66|BM5MB|MB5MM
Csíkszereda|CSÍ|Miercurea Ciuc|65|KS6SK|BK5BB
Dinamo Bükreş|DIN|Bükreş|74|KB0BK|BK5BB
Farul Köstence|FAR|Köstence|70|MB6BM|BM5BB
FCSB|FCS|Bükreş|77|KM5MK|MK5MM
Oțelul Galați|OȚE|Galați|70|KM6MK|BK5BB
Petrolul Ploiești|PET|Ploiești|69|AM5MA|BM5BB
Rapid Bükreş|RAP|Bükreş|74|RB5BR|BR5BB
Sepsi OSK|SEP|Sfântu Gheorghe|68|KB5BK|BK5BB
Universitatea Cluj|UCJ|Kaloşvar|73|BS5SB|SB5SS
Universitatea Craiova|UCV|Craiova|76|MB0MM|BM5BB
UTA Arad|UTA|Arad|69|KB0BK|BK5BB
Voluntari|VOL|Voluntari|66|BM5BB|MB5MM
"""]]],
["UA", "Ukrayna", "y:MA", "UA", [["Premier Lig", """
Bukovyna Çernivtsi|BUK|Çernivtsi|67|AS6SA|BS5BB
Çornomorets Odesa|ÇOR|Odesa|67|MS6SM|BM5BB
Dinamo Kiev|DYN|Kiev|77|BM5BB|MB5MM
Epitsentr|EPİ|Kamianets-Podilskyi|67|MB5MM|BM5BB
Harkiv|HAR|Harkiv|69|BM5MB|MB5MM
Karpaty Lviv|KRP|Lviv|70|YB5BY|BY5BB
Kolos Kovalivka|KOL|Kovalivka|69|SA5SS|BS5BB
Krıvbas|KRY|Krıvıy Rih|71|KB5KK|BK5BB
Kudrivka|KUD|Kudrivka|65|YA5YY|BY5BB
Livyi Bereh|LIV|Kiev|65|BC5BB|CB5CC
LNZ Çerkası|LNZ|Çerkası|71|PB5PP|BP5BB
Obolon Kiev|OBO|Kiev|67|YB5BY|BY5BB
Polissya Jitomir|POL|Jitomir|73|YA5YY|BY5BB
Şahtar Donetsk|ŞAH|Donetsk|80|OS6SS|BO5BB
Veres Rivne|VER|Rivne|67|KS6SS|BK5BB
Zorya Luhansk|ZOR|Luhansk|69|SB3SS|BS5BB
"""]]],
["HU", "Macaristan", "y:KBY", "HU", [["NB I", """
Debrecen|DVS|Debrecen|71|KB5BK|BK5BB
ETO Győr|ETO|Győr|73|YB0YY|BY5BB
Ferencváros|FTC|Budapeşte|79|YB6BY|BY5BB
Honvéd|HON|Budapeşte|66|KS3SK|BK5BB
Kisvárda|KIS|Kisvárda|67|KB5BK|BK5BB
MTK Budapeşte|MTK|Budapeşte|69|MB0BM|BM5BB
Nyíregyháza|NYÍ|Nyíregyháza|67|KM5MK|BK5BB
Paks|PAK|Paks|72|YB6BY|BY5BB
Puskás Akadémia|PUS|Felcsút|72|AM0MA|BM5BB
Újpest|UJP|Budapeşte|70|PB0PP|BP5BB
Vasas|VAS|Budapeşte|66|KM6MK|BK5BB
Zalaegerszeg|ZTE|Zalaegerszeg|69|MB6BM|BM5BB
"""]]],
["BG", "Bulgaristan", "y:BYK", "BG", [["1. Lig", """
Arda|ARD|Kırcaali|70|MB0MM|BM5BB
Botev Plovdiv|BPD|Filibe|70|AS0SA|SA5SS
Botev Vratsa|BVR|Vratsa|66|YK5YY|BY5BB
Çerno More|ÇER|Varna|70|YB6BY|BY5BB
CSKA 1948|948|Bistritsa|71|KB5BK|BK5BB
CSKA Sofya|CSK|Sofya|74|KB0KK|BK5BB
Dunav|DUN|Rusçuk|64|MB0BM|BM5BB
Levski Sofya|LEV|Sofya|76|MB0MM|BM5BB
Lokomotiv Plovdiv|LPD|Filibe|70|SB6SS|BS5BB
Lokomotiv Sofya|LSO|Sofya|68|KS6SK|BK5BB
Ludogorets|LUD|Razgrad|78|YB0YY|BY5BB
Septemvri|SEP|Sofya|65|KB6BK|BK5BB
Slavia Sofya|SLA|Sofya|68|BS5BB|SB5SS
Spartak Varna|SPV|Varna|67|CB6BC|LC5LL
"""]]],
["SK", "Slovakya", "s:SK", "CZ", [["1. Lig", """
Banská Bystrica|DBB|Banská Bystrica|67|KB6BK|BK5BB
DAC Dunajská Streda|DAC|Dunajská Streda|72|AM5MA|BM5BB
Komárno|KOM|Komárno|66|BK5BB|KB5KK
Košice|KOŠ|Košice|69|AM6MA|BM5BB
Podbrezová|POD|Podbrezová|68|KS5SK|BK5BB
Ružomberok|RUŽ|Ružomberok|67|OB0BO|BO5BB
Skalica|SKA|Skalica|66|YB5BY|BY5BB
Slovan Bratislava|SLO|Bratislava|76|CB0CC|BC5BB
Spartak Trnava|TRN|Trnava|72|KS6SK|BK5BB
Trenčín|TRE|Trenčín|68|KB0BK|BK5BB
Zemplín Michalovce|MIC|Michalovce|66|AM0MA|BM5BB
Žilina|ŽIL|Žilina|72|AY5YA|BY5BB
"""]]],
["SI", "Slovenya", "s:SI", "SR", [["PrvaLiga", """
Aluminij|ALU|Kidričevo|66|KB5KK|BK5BB
Bravo|BRV|Ljubljana|69|SO5SS|BO5BB
Brinje Grosuplje|BRI|Grosuplje|63|YS5SY|BY5BB
Celje|CEL|Celje|76|AM5MA|MA5MM
Koper|KOP|Koper|72|AM0MA|MA5MM
Maribor|MAR|Maribor|74|PA5PP|BP5BB
Mura|MUR|Murska Sobota|67|SB6SS|BS5BB
Nafta 1903|NAF|Lendava|64|MB5BM|BM5BB
Olimpija Ljubljana|OLI|Ljubljana|73|YB5YY|BY5BB
Radomlje|RDM|Radomlje|65|AM5MA|BM5BB
"""]]],
["BA", "Bosna-Hersek", "s:BA", "SR", [["Premier Lig", """
Borac Banja Luka|BOR|Banja Luka|73|KM6MK|BK5BB
BSK Banja Luka|BSK|Banja Luka|62|MB5MM|BM5BB
Čelik Zenica|ČEL|Zenica|65|SK6SS|BK5BB
Radnik Bijeljina|RDB|Bijeljina|65|MB0BM|BM5BB
Saraybosna|SAR|Saraybosna|72|RB0RR|BR5BB
Sloga Doboj|SLG|Doboj|65|KB5KK|BK5BB
Široki Brijeg|ŠİR|Široki Brijeg|68|BM0BB|MB5MM
Velež Mostar|VEL|Mostar|69|KB0KK|BK5BB
Zrinjski Mostar|ZRİ|Mostar|74|BK0BB|KB5KK
Željezničar|ŽEL|Saraybosna|70|MB0BM|BM5BB
"""]]],
["AL", "Arnavutluk", "s:AL", "AL", [["Kategoria Superiore", """
Dinamo City|DIN|Tiran|69|MB0BM|BM5BB
Egnatia|EGN|Rrogozhinë|70|ML6LM|BM5BB
Elbasani|ELB|Elbasan|68|AM6MA|BM5BB
Laçi|LAÇ|Laç|64|SB6SS|BS5BB
Partizani|PTZ|Tiran|69|KB0KK|BK5BB
Skënderbeu|SKË|Korçë|65|KB6BK|BK5BB
Teuta|TEU|Durrës|66|MB5MM|BM5BB
Tirana|TIR|Tiran|68|BM5MB|MB5MM
Vllaznia|VLL|İşkodra|69|KL6LK|BK5BB
Vora|VOR|Vorë|64|YB5YY|BY5BB
"""]]],
["AZ", "Azerbaycan", "s:AZ", "AZ", [["Premyer Liqa", """
Araz Naxçıvan|ARZ|Nahçıvan|70|AS5SA|BS5BB
Gabala|QƏB|Qabala|66|KS5SK|BK5BB
İmişli|İMİ|İmişli|65|YB5YY|BY5BB
Kapaz|KƏP|Gence|65|YA6YY|BY5BB
Neftçi|NEF|Bakü|71|SB6SS|BS5BB
Karabağ|QAR|Ağdam|79|SB5SS|BS5BB
Sabah|SAB|Bakü|73|MB5MM|BM5BB
Şafa|ŞAF|Bakü|64|BM5MB|MB5MM
Şamahı|ŞAM|Şamahı|66|YB5YY|BY5BB
Sumqayıt|SUM|Sumqayıt|67|MB0BM|BM5BB
Turan Tovuz|TUR|Tovuz|70|KB5KK|BK5BB
Zira|ZİR|Bakü|71|BC5BB|CB5CC
"""]]],
["CY", "Güney Kıbrıs", "s:CY", "GR", [["1. Lig", """
AEK Larnaca|AEK|Larnaka|75|AY5YA|YA5YY
AEL Limassol|AEL|Limasol|69|AM0MA|BM5BB
Anorthosis|ANO|Mağusa|69|MB0BM|BM5BB
APOEL|APO|Lefkoşa|73|AM5MA|MA5MM
Apollon Limassol|APL|Limasol|73|MB0MM|BM5BB
Aris Limassol|ARL|Limasol|74|YB5YY|BY5BB
Karmiotissa|KRM|Limasol|64|YB6YY|BY5BB
Krasava|KRS|Limasol|66|SB5SS|BS5BB
Nea Salamina|NEA|Mağusa|65|KB0BK|BK5BB
Olympiakos Lefkoşa|OLN|Lefkoşa|66|YS6SY|BY5BB
Omonia 29M|O29|Lefkoşa|63|YB5BY|BY5BB
Omonia Aradippou|OMA|Aradippou|66|YB0BY|BY5BB
Omonia Lefkoşa|OMO|Lefkoşa|76|YB0BY|BY5BB
Pafos|PAF|Baf|77|MB5MM|BM5BB
"""]]],
["RU", "Rusya", "y:BMK", "UA", [["Premier Lig", """
Ahmat Grozni|AHM|Grozni|70|YB0YY|BY5BB
Akron Tolyatti|AKR|Tolyatti|69|SB5SS|BS5BB
Baltika|BAL|Kaliningrad|72|MB0BM|BM5BB
CSKA Moskova|CSK|Moskova|76|KM6MK|BK5BB
Dinamo Mahaçkale|DMA|Mahaçkale|69|MB5MM|BM5BB
Dinamo Moskova|DMO|Moskova|76|MB0BM|BM5BB
Fakel Voronej|FAK|Voronej|67|LK5LL|BL5BB
Krasnodar|KRA|Krasnodar|79|SY0SS|BS5BB
Krylia Sovetov|KRS|Samara|70|YM6MY|BM5BB
Lokomotiv Moskova|LOK|Moskova|77|KY0KK|BK5BB
Orenburg|ORE|Orenburg|68|MB0MM|BM5BB
Rodina|ROD|Moskova|67|MK5MM|BM5BB
Rostov|ROS|Rostov|72|AM0MA|MA5MM
Rubin Kazan|RUB|Kazan|72|RY5RR|BR5BB
Spartak Moskova|SPM|Moskova|77|KB5BK|BK5BB
Zenit|ZEN|St. Petersburg|81|CB0CC|BC5BB
"""]]],
["IE", "İrlanda", "d:YBO", "EN", [["Premier Division", """
Bohemians|BOH|Dublin|68|KS6SK|BK5BB
Derry City|DER|Derry|69|KB6SK|BK5BB
Drogheda United|DRO|Drogheda|66|RC5CR|BR5BB
Dundalk|DUN|Dundalk|67|BS0SB|SB5SS
Galway United|GAL|Galway|65|RB0RR|BR5BB
Shamrock Rovers|SHA|Dublin|72|YB2BY|SY5SS
Shelbourne|SHE|Dublin|70|KB0BK|BK5BB
Sligo Rovers|SLI|Sligo|65|KB0BK|BK5BB
St Patrick's Athletic|STP|Dublin|69|KB5BK|BK5BB
Waterford|WAT|Waterford|64|MB0MM|BM5BB
"""]]],
["FI", "Finlandiya", "h:BM", "FI", [["Veikkausliiga", """
AC Oulu|OUL|Oulu|66|MB5BM|BM5BB
Gnistan|GNİ|Helsinki|67|AM5MA|BM5BB
HJK|HJK|Helsinki|73|MB6MM|BM5BB
IFK Mariehamn|MAR|Mariehamn|64|YB5YY|BY5BB
Ilves|ILV|Tampere|71|YA6YY|BY5BB
Inter Turku|INT|Turku|71|MS6SM|BM5BB
Jaro|JAR|Pietarsaari|64|KB5KK|BK5BB
KuPS|KPS|Kuopio|73|AS0SA|BS5BB
Lahti|LAH|Lahti|66|SB0SS|BS5BB
SJK|SJK|Seinäjoki|69|SO5SS|BO5BB
TPS|TPS|Turku|65|SB6SS|BS5BB
VPS|VPS|Vaasa|67|SB6SS|KB5KK
"""]]],
["IL", "İsrail", "s:IL", "IL", [["Premier Lig", """
Beitar Jerusalem|BEI|Kudüs|74|AS0SA|SA5SS
Bnei Sakhnin|SAK|Sakhnin|67|KB6BK|BK5BB
Hapoel Be'er Sheva|HBS|Be'er Sheva|76|KB0KK|BK5BB
Hapoel Haifa|HHA|Hayfa|70|KS5SK|BK5BB
Hapoel Jerusalem|HJE|Kudüs|67|KS6SK|BK5BB
Hapoel Petah Tikva|HPT|Petah Tikva|69|MB5MM|BM5BB
Hapoel Ramat Gan|HRG|Ramat Gan|64|KB5BK|BK5BB
Hapoel Tel Aviv|HTA|Tel Aviv|74|KB0KK|BK5BB
Ironi Kiryat Shmona|KSH|Kiryat Shmona|67|MB6BM|BM5BB
Ironi Tiberias|TIB|Tiberya|66|MB5MM|BM5BB
Maccabi Haifa|MHA|Hayfa|76|YB0BY|BY5BB
Maccabi Netanya|MNE|Netanya|69|AS0SA|BS5BB
Maccabi Petah Tikva|MPT|Petah Tikva|66|CB5BC|BC5BB
Maccabi Tel Aviv|MTA|Tel Aviv|77|AM0MA|MA5MM
"""]]],
["BR", "Brezilya", "s:BR", "PT", [["Série A", """
Athletico Paranaense|CAP|Curitiba|77|KS6SS|BK5BB
Atlético Mineiro|CAM|Belo Horizonte|78|SB6SB|BS5BB
Bahia|BAH|Salvador|78|BM5MK|MK6MM
Botafogo|BOT|Rio de Janeiro|79|SB6SG|BS5BB
Chapecoense|CHA|Chapecó|70|YB0YY|BY5BB
Corinthians|COR|São Paulo|78|BS0SB|SB5SS
Coritiba|CFC|Curitiba|73|BY5SB|YB6YY
Cruzeiro|CRU|Belo Horizonte|81|MB0BM|BM5BB
Flamengo|FLA|Rio de Janeiro|84|KS2BK|BK5BB
Fluminense|FLU|Rio de Janeiro|79|RY6BB|BR5BB
Grêmio|GRE|Porto Alegre|77|CS6SB|BC5BB
Internacional|INT|Porto Alegre|77|KB0BK|BK5BB
Mirassol|MIR|Mirassol|75|AY0YA|BY5BB
Palmeiras|PAL|São Paulo|84|YB0BY|BY5BB
RB Bragantino|RBB|Bragança Paulista|76|BK5BB|SK5SS
Remo|REM|Belém|70|LB0LL|BL5BB
Santos|SAN|Santos|76|BS0BB|SB6SS
São Paulo|SAO|São Paulo|78|BK2BB|KS6SK
Vasco da Gama|VAS|Rio de Janeiro|76|SB4SS|BS4BB
Vitória|VIT|Salvador|72|KS2SK|BK5BB
"""]]],
["AR", "Arjantin", "y:CBC", "AR", [["Primera División", """
Aldosivi|ALD|Mar del Plata|68|YA6YY|BY5BB
Argentinos Juniors|ARG|Buenos Aires|75|KB4KK|BK5BB
Atlético Tucumán|ATU|Tucumán|71|CB6BC|LC5LL
Banfield|BAN|Banfield|70|YB6BY|BY5BB
Barracas Central|BCE|Buenos Aires|71|KB6BK|BK5BB
Belgrano|BEL|Córdoba|73|CS0SC|BC5BB
Boca Juniors|BOC|Buenos Aires|80|LA5LL|AL5AA
Central Córdoba|CCO|Santiago del Estero|70|SB6SS|BS5BB
Defensa y Justicia|DYJ|Florencio Varela|72|AY5YA|YA5YY
Deportivo Riestra|RIE|Buenos Aires|70|SB0SS|BS5BB
Estudiantes La Plata|EST|La Plata|77|KB6SK|BK5BB
Estudiantes Río Cuarto|ERC|Río Cuarto|67|CB0SC|BC5BB
Gimnasia La Plata|GLP|La Plata|71|BL5BB|LB5LL
Gimnasia Mendoza|GME|Mendoza|68|BS6SB|SB5SS
Huracán|HUR|Buenos Aires|72|BK0BB|KB5KK
Independiente|IND|Avellaneda|75|KB0MK|BK5BB
Independiente Rivadavia|IRI|Mendoza|73|LB0LL|BL5BB
Instituto|INS|Córdoba|71|KB6BK|BK5BB
Lanús|LAN|Lanús|75|RB0RR|BR5BB
Newell's Old Boys|NEW|Rosario|71|KS3SS|BK5BB
Platense|PLA|Buenos Aires|72|BV5VB|VB5VV
Racing Club|RAC|Avellaneda|78|CB6SC|LC5LL
River Plate|RIV|Buenos Aires|81|BK4SB|KS5SK
Rosario Central|ROS|Rosario|76|MA6MA|BM5BB
San Lorenzo|SLO|Buenos Aires|72|MK6MM|BM5BB
Sarmiento|SAR|Junín|69|YB0YY|BY5BB
Talleres|TAL|Córdoba|74|LB6LL|BL5BB
Tigre|TIG|Victoria|72|MK5MM|BM5BB
Unión|UNI|Santa Fe|72|KB6BK|BK5BB
Vélez Sarsfield|VEL|Buenos Aires|75|BM7BB|MB7MM
"""]]],
["UY", "Uruguay", "s:UY", "AR", [["Primera División", """
Albion|ALB|Montevideo|66|MK5MM|BM5BB
Boston River|BOS|Florida|68|KY5KK|BK5BB
Central Español|CES|Montevideo|65|KM6KK|BK5BB
Cerro|CER|Montevideo|66|CB6SC|BC5BB
Cerro Largo|CLA|Melo|67|MB6BM|BM5BB
Danubio|DAN|Montevideo|69|BS4BB|SB4SS
Defensor Sporting|DEF|Montevideo|71|PB0PP|BP5BB
Deportivo Maldonado|DMA|Maldonado|66|YK5YY|BY5BB
Juventud|JUV|Las Piedras|67|MB6BM|BM5BB
Liverpool Montevideo|LIV|Montevideo|70|SM6SS|BM5BB
Montevideo City Torque|TOR|Montevideo|69|CB0CC|BC5BB
Montevideo Wanderers|WAN|Montevideo|68|SB6SS|BS5BB
Nacional|NAC|Montevideo|76|BM0MB|KM5MK
Peñarol|PEÑ|Montevideo|76|AS6SA|SA5SS
Progreso|PRO|Montevideo|65|AK6KA|BK5BB
Racing Montevideo|RAC|Montevideo|68|YB6BY|BY5BB
"""]]],
["MX", "Meksika", "d:YBK", "ES", [["Liga MX", """
América|AME|Meksiko|80|AL5LA|LA5LL
Atlante|ATL|Meksiko|69|MR6MM|BM5BB
Atlas|ATS|Guadalajara|72|KS3SS|BK5BB
Atlético San Luis|ASL|San Luis Potosí|71|KB6MK|BK5BB
Cruz Azul|CAZ|Meksiko|79|MB0BM|BM5BB
Guadalajara|GDL|Guadalajara|78|KB6MB|BK5BB
Juárez|JUA|Ciudad Juárez|71|YK5YY|BY5BB
León|LEÓ|León|73|YB0BY|BY5BB
Monterrey|MTY|Monterrey|79|BM6MB|LB5LL
Necaxa|NEC|Aguascalientes|72|KB6BK|BK5BB
Pachuca|PAC|Pachuca|75|MB6BM|BM5BB
Puebla|PUE|Puebla|69|BM4BB|MB4MM
Pumas UNAM|PUM|Meksiko|74|LN0LL|BL5BB
Querétaro|QRO|Querétaro|70|MS6SM|BM5BB
Santos Laguna|SLA|Torreón|70|YB2BY|BY5BB
Tigres UANL|TIG|Monterrey|79|AM5MA|MA5MM
Tijuana|TIJ|Tijuana|73|KS5SK|BK5BB
Toluca|TOL|Toluca|81|KB0KK|BK5BB
"""]]],
["US", "ABD ve Kanada", "s:US", "EN", [["MLS", """
Atlanta United|ATL|Atlanta|73|KS6SS|BK5BB
Austin FC|AUS|Austin|73|YS6SS|BY5BB
CF Montréal|MTL|Montréal|71|MS6SM|BM5BB
Charlotte FC|CLT|Charlotte|74|CS0SC|BC5BB
Chicago Fire|CHI|Chicago|74|KB5KK|BM5BB
Colorado Rapids|COL|Denver|72|RC5RR|BR5BB
Columbus Crew|CLB|Columbus|75|AS0SA|SA5SS
D.C. United|DC|Washington|70|SK5SS|BS5BB
FC Cincinnati|CIN|Cincinnati|77|LO5LL|BO5BB
FC Dallas|DAL|Dallas|73|KM2BK|BM5BB
Houston Dynamo|HOU|Houston|73|OS0OO|SO5SS
Inter Miami|MIA|Miami|80|ES0EE|SE5SS
LA Galaxy|LAG|Los Angeles|73|BL4BB|LA4LL
Los Angeles FC|LAF|Los Angeles|79|SN0SS|BS5BB
Minnesota United|MIN|St. Paul|75|GC5SG|SC5SS
Nashville SC|NSH|Nashville|75|AL0AA|LA5LL
New England Revolution|NE|Boston|71|LK5LL|BL5BB
New York City FC|NYC|New York|76|CL0CC|LC5LL
New York Red Bulls|RBN|New York|74|BK0KB|LK5LL
Orlando City|ORL|Orlando|75|PB0PP|BP5BB
Philadelphia Union|PHI|Philadelphia|75|LN5LL|CL5LC
Portland Timbers|POR|Portland|73|DA5DD|BD5BB
Real Salt Lake|RSL|Salt Lake City|73|KM5MM|BM5BB
San Diego FC|SD|San Diego|77|GM5GG|LG5LL
San Jose Earthquakes|SJ|San Jose|73|SM5SS|BS5BB
Seattle Sounders|SEA|Seattle|77|HM0MH|LH5LL
Sporting Kansas City|SKC|Kansas City|70|CL5LL|LC5LL
St. Louis City|STL|St. Louis|72|EL0EE|LE5LL
Toronto FC|TOR|Toronto|71|KG0KK|BK5BB
Vancouver Whitecaps|VAN|Vancouver|78|BL5BB|LC5LL
"""]]],
["SA", "Suudi Arabistan", "s:SA", "SA", [["Pro League", """
Abha|ABH|Abha|69|CB6BC|LC5LL
Al-Ahli|AHL|Cidde|81|YB0BY|BY5BB
Al-Diriyah|DİR|Diriye|72|VB5VV|BV5BB
Al-Ettifaq|ETT|Dammam|74|KY5KK|BK5BB
Al-Faisaly|FSL|Harmah|68|RB5RR|BR5BB
Al-Fateh|FAT|Al-Ahsa|72|MY5MM|BM5BB
Al-Fayha|FAY|Mecmaa|70|OL5LO|BO5BB
Al-Hazem|HAZ|Er-Rass|69|AM5MA|BM5BB
Al-Hilal|HİL|Riyad|84|MB0MM|BM5BB
Al-Ittihad|İTT|Cidde|81|AS6SS|BS5BB
Al-Khaleej|KHA|Seyhat|72|AY5YA|BY5BB
Al-Kholood|KHO|Er-Rass|70|SB6SS|BS5BB
Al-Nassr|NAS|Riyad|83|AM0MA|MA5MM
Al-Qadsiah|QAD|Hubar|80|KA5KK|BK5BB
Al-Riyadh|RİY|Riyad|69|KS6SK|BK5BB
Al-Shabab|ŞBB|Riyad|73|BS5SB|SB5SS
Al-Taawoun|TAA|Büreyde|75|AM5AA|MA5MM
Neom|NEO|Tebük|75|SG5SS|BG5BB
"""]]],
["JP", "Japonya", "s:JP", "JP", [["J1 Ligi", """
Avispa Fukuoka|AVI|Fukuoka|71|LG5LL|BL5BB
Cerezo Osaka|CER|Osaka|74|EL0LE|BE5BB
Fagiano Okayama|FAG|Okayama|70|RL5LR|BR5BB
FC Tokyo|FCT|Tokyo|73|MK3MM|BM5BB
Gamba Osaka|GAM|Osaka|74|MS6SM|BM5BB
JEF United Chiba|JEF|Çiba|70|AY5YA|BY5BB
Kashima Antlers|KAS|Kashima|77|KL0LK|BK5BB
Kashiwa Reysol|REY|Kashiwa|76|AS0AA|BS5BB
Kawasaki Frontale|KAW|Kawasaki|75|CS0BC|BC5BB
Kyoto Sanga|KYO|Kyoto|74|PB0PP|BP5BB
Machida Zelvia|MAC|Machida|76|MB5MM|BM5BB
Mito HollyHock|MİT|Mito|69|MS5MM|BM5BB
Nagoya Grampus|NAG|Nagoya|72|KO0KK|BK5BB
Sanfrecce Hiroshima|HİR|Hiroşima|77|PB0PP|BP5BB
Shimizu S-Pulse|SPU|Şizuoka|71|OM5OO|BO5BB
Tokyo Verdy|VER|Tokyo|71|YB0BY|BY5BB
Urawa Red Diamonds|URA|Saitama|75|KS0BS|BK5SB
V-Varen Nagasaki|VVN|Nagazaki|70|MO5MM|BM5BB
Vissel Kobe|KOB|Kobe|77|RB0RR|BR5BB
Yokohama F. Marinos|YFM|Yokohama|74|MB0BK|BM5BB
"""]]],
]

## Uydurma oyuncu adları için ülke havuzları (Türkçe havuz Teams.FIRST/LAST). Gerçek futbolcu kastedilmez;
## yaygın ad ve soyadlardan rastgele eşlenir, çok tanınan futbolcu soyadları bilerek konmadı.
const ADLAR := {
	"EN": ["Alfie Archie Callum Connor Dylan Elliot Finley George Harvey Jamie Joel Lewis Logan Nathan Oliver Reece Rhys Toby Tyler Zack", "Ashdown Barlow Bexley Calloway Cartmell Dunmore Eastwick Farley Garside Hartnell Holloway Kirkby Langford Marlowe Norcott Pemberton Radley Stanhope Thornley Whitcombe"],
	"ES": ["Adrián Aitor Álvaro Bruno Carlos Darío Diego Gonzalo Hugo Iker Izan Javier Joel Lucas Mateo Nicolás Óscar Raúl Rubén Unai", "Abellán Barrientos Cabrera Cifuentes Echarri Espejo Galindo Herranz Lozoya Marchena Montalbán Olmedo Pedraza Quesada Rebollo Santamaría Tejedor Urrutia Valverde Zamorano"],
	"IT": ["Alessio Andrea Christian Dario Davide Edoardo Emanuele Fabio Gabriele Giacomo Jacopo Leonardo Luca Matteo Michele Nicolò Pietro Riccardo Samuele Tommaso", "Albanesi Bellandi Carrozza Castagna Corsetti Damiani Fabbri Ferrante Galvani Lombardini Marchetto Montini Orsini Palmieri Quaranta Ravelli Santoro Tedesco Valentini Zorzi"],
	"DE": ["Anton Ben Emil Erik Fabian Felix Finn Hannes Jakob Jannik Jonas Julian Kilian Lennart Linus Moritz Niklas Paul Simon Tobias", "Altmann Baumgart Brandner Dorn Eichhorn Falkner Gerstner Hartwig Ilgner Kessler Lindner Moser Neubauer Oberhauser Pfeiffer Reuter Steinbach Thalmann Vogler Wieland"],
	"FR": ["Adrien Antoine Baptiste Bastien Clément Corentin Damien Enzo Florian Gaël Hugo Jules Léo Loïc Mathis Maxime Nathan Quentin Théo Yanis", "Aubertin Beaumont Carlier Delacroix Delmas Fontaine Garnier Hébert Jourdan Lacombe Lefort Marchand Moreau Noiret Perrin Rousselet Sauvage Tessier Vasseur Villard"],
	"PT": ["Afonso André Caio Davi Diogo Eduardo Fábio Gonçalo Gustavo Henrique Igor João Leandro Miguel Murilo Nuno Rafael Renan Tiago Vítor", "Abrantes Azevedo Barroso Cardim Carvalhal Damasceno Esteves Figueira Garrido Lacerda Magalhães Meireles Nogueira Pacheco Queiroga Ramalho Sampaio Tavares Valadares Xavier"],
	"NL": ["Bas Bram Daan Dirk Finn Gijs Jasper Jelle Joost Koen Lars Luuk Maarten Niels Pim Ruben Sem Stijn Thijs Wout", "Aalders Bakhuis Brouwers Dekker Engelen Geerts Hendriks Jonker Kuipers Lammers Meijering Nijhuis Oosterhof Postma Reinders Schouten Terpstra Veenstra Wessels Zijlstra"],
	"NO": ["Anders Axel Emil Erik Filip Gustav Henrik Isak Jakob Joakim Kasper Lukas Magnus Mathias Mikkel Nils Oskar Rasmus Simen Tobias", "Aronsen Bakken Berglund Dahlgren Ekström Falk Granlund Haugland Holmgaard Kvist Lindberg Lunde Myhre Nordahl Nyström Ravn Sandvik Skov Thorsen Winther"],
	"PL": ["Adam Bartosz Dawid Dominik Filip Hubert Jakub Kacper Kamil Karol Konrad Łukasz Maciej Marcel Mateusz Oskar Patryk Paweł Szymon Tomasz", "Adamski Bielecki Czerwiński Domański Gajewski Głowacki Jankowski Kaczmarek Kubiak Lisowski Malinowski Nowicki Ostrowski Pawlak Rutkowski Sikora Szulc Urban Wilk Zawadzki"],
	"CZ": ["Adam Daniel David Dominik Filip Jakub Jan Jiří Karel Lukáš Marek Martin Matěj Michal Ondřej Patrik Petr Radek Tomáš Vojtěch", "Beneš Blažek Černý Doležal Fiala Hájek Holub Janda Kadlec Kolář Kubát Mareš Navrátil Pokorný Růžička Sedlák Šimek Urban Vaněk Zeman"],
	"SR": ["Aleksa Boris Darko Dejan Filip Goran Igor Ivan Josip Luka Marko Matej Mihajlo Milan Nemanja Nikola Petar Stefan Uroš Viktor", "Babić Barišić Dragić Filipović Grubišić Horvat Obradić Jurić Knežević Lazić Zubac Novosel Pavić Radović Stanojlović Tadin Vidović Vukić Zorić Živić"],
	"RO": ["Adrian Alexandru Andrei Bogdan Claudiu Cosmin Cristian Daniel Darius Eduard Gabriel Ionuț Laurențiu Marius Mihai Răzvan Robert Sergiu Ștefan Vlad", "Albu Bălan Barbu Ciobanu Cojocaru Drăgulescu Dumitru Ene Florea Grigore Ilie Lungu Moldovan Neagu Olaru Pavel Rusu Stoica Tudor Voicu"],
	"HU": ["Ádám Attila Balázs Barnabás Bence Botond Csaba Dániel Dávid Gábor Gergő István Kristóf László Levente Márk Máté Milán Norbert Zsolt", "Antal Bakos Bordás Bíró Csonka Dudás Fazekas Gáspár Halász Jónás Kelemen Lengyel Lukács Major Németh Orosz Pintér Somogyi Takács Vörös"],
	"BG": ["Aleksandar Angel Boyan Daniel Dimitar Emil Georgi Hristo İvan İvaylo Kaloyan Kristian Martin Nikolay Petar Plamen Radoslav Stefan Todor Viktor", "Angelov Atanasov Borisov Dinev Genov Hristov İlkov Kirilov Kolev Marinov Mihaylov Nedev Pavlov Penev Rangelov Stanev Todorov Vasilev Yankov Zlatev"],
	"UA": ["Andriy Anton Artem Bohdan Danylo Denys Dmytro Illya Ivan Kyrylo Maksym Mykola Nazar Oleh Pavlo Roman Serhiy Taras Vadym Yehor", "Babenko Bondar Demçenko Doroşenko Havrıluk Kovalenko Kravets Kuzmenko Lısenko Marçenko Melnık Moroz Oliynık Panasenko Rudenko Savçenko Şapoval Tkaçuk Vlasenko Zahorodni"],
	"GR": ["Alexandros Andreas Angelos Apostolos Christos Dimitris Fotis Giannis Giorgos Ilias Konstantinos Lefteris Manolis Michalis Nikos Panagiotis Petros Spyros Stavros Vasilis", "Alexiou Anastasiou Antoniou Dimitriou Economou Fotiou Galanis Ioannou Kalogeras Karras Lambrou Makris Markou Nikolaidis Pappas Raptis Sarantis Spanos Vlahos Zafeiriou"],
	"AZ": ["Anar Araz Aydın Cavid Elçin Elvin Emin Farid Fuad Kamran Murad Nicat Orxan Ramil Rauf Rəşad Samir Tural Vüqar Zaur", "Abbasov Bağırov Cəfərov Əliyev Fərəcov Həsənov Hüseynli İbrahimli İsmayılov Kərimov Mehdiyev Məmmədli Nəbiyev Orucov Quliyev Rəhimli Rzayev Salmanov Vəliyev Zeynallı"],
	"AL": ["Albi Alban Ardit Arlind Bledar Dritan Endri Enea Erion Ermal Fatos Gentian Ilir Klajdi Kreshnik Lorik Luan Redon Sokol Valon", "Beqiri Bushi Dervishi Doda Gjoni Hasani Hoxhaj Kola Koçi Leka Lika Marku Meta Ndreu Prifti Rama Shehu Tafa Vata Zefi"],
	"IL": ["Adir Alon Amit Ariel Barak Dan Eitan Gal Guy Idan Itay Lior Nadav Noam Ofir Omer Ran Roy Tomer Yonatan", "Adler Amsalem Avidan Barzilai Carmeli Dagan Elbaz Friedman Gabay Harari Kadosh Lavi Malka Nahum Ohana Peled Rosen Shalev Tzur Yosef"],
	"AR": ["Agustín Bautista Bruno Ezequiel Facundo Federico Franco Gastón Ignacio Joaquín Juan Lautaro Luciano Marcos Matías Maximiliano Nahuel Santiago Tomás Valentín", "Almada Barrera Bustamante Caballero Cáceres Figueroa Funes Godoy Iriarte Ledesma Maidana Miranda Ojeda Olivera Peralta Quiroga Roldán Salvatierra Vallejos Zárate"],
	"JP": ["Daichi Daiki Haruto Hayato Hiroki Kaito Kazuki Kenta Koki Naoki Ren Riku Ryota Shota Sora Takumi Tatsuya Tsubasa Yamato Yuto", "Arakawa Fuwa Hanazawa Igarashi Jinbo Kitamori Kurokawa Mizushima Nishizono Onodera Sakuraba Shiraki Takenaka Tomioka Uehara Wakabayashi Yanagida Yoshimura Yukawa Zaizen"],
	"FI": ["Aleksi Antti Eero Elias Henri Jaakko Janne Joona Juho Kalle Lauri Matias Mikael Niko Oskari Otto Petteri Roope Samuli Ville", "Aalto Hakala Heikkinen Järvinen Kallio Karjalainen Koskela Laine Lehtonen Mäkinen Niemi Ojala Peltonen Rantanen Saarinen Salonen Tuominen Vainio Virtanen Ylönen"],
	"SA": ["Abdullah Ahmed Ali Bandar Fahad Faisal Hassan İbrahim Khalid Majed Mohammed Nasser Omar Saad Salman Sultan Talal Turki Yasser Ziyad", "Al-Adwani Al-Anazi Al-Asiri Al-Bishi Al-Dawood Al-Fahmi Al-Ghanem Al-Harbi Al-Jaber Al-Malki Al-Mutairi Al-Omari Al-Otaibi Al-Qahtani Al-Rashid Al-Saleh Al-Shammari Al-Subaie Al-Yami Al-Zahrani"],
}

## Ligler ve ülkeler (takım sırasıyla). Teams.list() kurulurken dolar.
static var ligler: Array = []      # {ulke, ad, takimlar: [takım sırası]}
static var ulkeler: Array = []     # {kod, ad, bayrak, ligler: [lig sırası]}
static var _sira := {}             # "TR/Galatasaray" -> takım sırası

static func _forma(s: String) -> Dictionary:
	return {"shirt": RENK[s[0]], "shirt2": RENK[s[1]], "pattern": int(s[2]), "trim": RENK[s[1]], "shorts": RENK[s[3]], "socks": RENK[s[4]]}

## Oyunun kendi 16 kulübünün ardına gerçek kulüpleri ekler. Uydurma kulüpler hep 0-15'tir: eski lig ve kupa kayıtları bozulmaz.
static func kur(uydurma: Array) -> Array:
	ligler = []
	ulkeler = []
	_sira = {}
	var out := uydurma.duplicate()
	if GERCEK:
		var dizilis := ["4-2-3-1", "4-3-3", "4-4-2", "4-2-3-1", "4-3-3", "3-5-2", "4-1-4-1", "4-2-3-1", "5-3-2", "4-4-2"]
		var tarz := ["balanced", "possession", "counter", "press", "wing"]
		for u: Array in ULKELER:
			var ud := {"kod": u[0], "ad": u[1], "bayrak": u[2], "ligler": []}
			for l: Array in u[4]:
				var ld := {"ulke": ulkeler.size(), "ad": l[0], "takimlar": []}
				for satir: String in (l[1] as String).strip_edges().split("\n"):
					var p := satir.split("|")
					var key := "%s/%s" % [u[0], p[0]]
					var h := absi(hash(key))
					_sira[key] = out.size()
					(ld.takimlar as Array).append(out.size())
					out.append({"name": p[0], "short": p[1], "city": p[2], "rating": int(p[3]), "formation": dizilis[h % 10], "style": tarz[(h / 10) % 5],
						"home": _forma(p[4]), "away": _forma(p[5]), "anahtar": key, "lig": ligler.size(), "ulke": ulkeler.size(), "havuz": u[3]})
				(ud.ligler as Array).append(ligler.size())
				ligler.append(ld)
			ulkeler.append(ud)
	# Oyunun uydurma kulüpleri en sonda kendi ligi olarak durur
	var son := {"ulke": ulkeler.size(), "ad": "DERBİ Ligi", "takimlar": []}
	for i in uydurma.size():
		var t: Dictionary = out[i]
		t["anahtar"] = "DRB/" + str(t.name)
		t["lig"] = ligler.size()
		t["ulke"] = ulkeler.size()
		_sira[t.anahtar] = i
		(son.takimlar as Array).append(i)
	ulkeler.append({"kod": "DRB", "ad": "Uydurma takımlar" if GERCEK else "DERBİ", "bayrak": "s:DRB", "ligler": [ligler.size()]})
	ligler.append(son)
	return out

static func lig_of(ti: int) -> Dictionary:
	return ligler[int(Teams.list()[ti].lig)]

static func lig_adi(ti: int) -> String:
	var l := lig_of(ti)
	var u: Dictionary = ulkeler[int(l.ulke)]
	return str(l.ad) if u.kod == "DRB" else "%s  •  %s" % [u.ad, l.ad]

static func anahtar(ti: int) -> String:
	return str(Teams.list()[ti].anahtar)

## Kayıtlı anahtarın bugünkü sırası; kulüp artık listede yoksa -1.
static func bul(key: String) -> int:
	Teams.list()
	return int(_sira.get(key, -1))

## Aynı ligin içinde d kadar ilerler.
static func kaydir(ti: int, d: int) -> int:
	var l: Array = lig_of(ti).takimlar
	return int(l[posmod(l.find(ti) + d, l.size())])

## İlk açılışta seçili gelen iki takım.
static func varsayilan() -> Array:
	var a := bul("TR/Galatasaray")
	var b := bul("TR/Fenerbahçe")
	return [a, b] if a >= 0 and b >= 0 else [0, 1]

static var _ad_onbellek := {}
static func ad_havuzu(kod: String) -> Array:
	if not _ad_onbellek.has(kod):
		_ad_onbellek[kod] = [Teams.FIRST, Teams.LAST] if not ADLAR.has(kod) else [Array((ADLAR[kod][0] as String).split(" ")), Array((ADLAR[kod][1] as String).split(" "))]
	return _ad_onbellek[kod]
