const fs = require('node:fs');
const zlib = require('node:zlib');

const assignment = JSON.parse(fs.readFileSync('historical_events_20261206_07_assignment.json', 'utf8'));
const output = 'SSC_Door_Opening_Closing_History_06-07_Dec_2026.xlsx';
const headers = ['DATE','MALL / HYPER','LEVEL','DOOR LOCATION','DOOR ID','QR ID','EVENT TYPE (OPENING / CLOSING)','STAFF NAME','BADGE NUMBER','TIME'];

const xml = value => String(value ?? '').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;').replace(/'/g,'&apos;');

const crcTable = (() => { const t=[]; for(let n=0;n<256;n++){let c=n;for(let k=0;k<8;k++)c=(c&1)?(0xedb88320^(c>>>1)):(c>>>1);t[n]=c>>>0;} return t; })();
function crc32(buf) { let c=0xffffffff; for(const b of buf)c=crcTable[(c^b)&255]^(c>>>8); return (c^0xffffffff)>>>0; }

function zip(entries) {
  const local=[]; const central=[]; let offset=0;
  for (const [name, content] of entries) {
    const data=Buffer.isBuffer(content)?content:Buffer.from(content,'utf8');
    const nameBuf=Buffer.from(name,'utf8');
    const crc=crc32(data);
    const method=0;
    const localHeader=Buffer.alloc(30);
    localHeader.writeUInt32LE(0x04034b50,0); localHeader.writeUInt16LE(20,4); localHeader.writeUInt16LE(0,6); localHeader.writeUInt16LE(method,8); localHeader.writeUInt32LE(0,10); localHeader.writeUInt32LE(crc,14); localHeader.writeUInt32LE(data.length,18); localHeader.writeUInt32LE(data.length,22); localHeader.writeUInt16LE(nameBuf.length,26); localHeader.writeUInt16LE(0,28);
    local.push(localHeader,nameBuf,data);

    const centralHeader=Buffer.alloc(46);
    centralHeader.writeUInt32LE(0x02014b50,0); centralHeader.writeUInt16LE(20,4); centralHeader.writeUInt16LE(20,6); centralHeader.writeUInt16LE(0,8); centralHeader.writeUInt16LE(method,10); centralHeader.writeUInt32LE(0,12); centralHeader.writeUInt32LE(crc,16); centralHeader.writeUInt32LE(data.length,20); centralHeader.writeUInt32LE(data.length,24); centralHeader.writeUInt16LE(nameBuf.length,28); centralHeader.writeUInt16LE(0,32); centralHeader.writeUInt16LE(0,34); centralHeader.writeUInt16LE(0,36); centralHeader.writeUInt16LE(0,38); centralHeader.writeUInt32LE(0,40); centralHeader.writeUInt32LE(offset,42);
    central.push(centralHeader,nameBuf);
    offset += 30+nameBuf.length+data.length;
  }
  const centralBuf=Buffer.concat(central); const localBuf=Buffer.concat(local);
  const end=Buffer.alloc(22); end.writeUInt32LE(0x06054b50,0); end.writeUInt16LE(entries.length,8); end.writeUInt16LE(entries.length,10); end.writeUInt32LE(centralBuf.length,12); end.writeUInt32LE(localBuf.length,16); end.writeUInt16LE(0,20);
  return Buffer.concat([localBuf,centralBuf,end]);
}

function colName(n){let s='';for(let i=n;i>=0;i=Math.floor(i/26)-1)s=String.fromCharCode(65+(i%26))+s;return s;}

function autoWidths(rows) {
  const widths=headers.map(h=>h.length);
  for(const row of rows) for(let c=0;c<headers.length;c++) widths[c]=Math.max(widths[c],String(row[c]??'').length);
  return widths.map(w=>Math.min(42,Math.max(10,w+3)));
}

function worksheet(rows, title) {
  let maxRef=`A1:J${rows.length+1}`;
  const widths=autoWidths(rows);
  const sheetRows=[];
  sheetRows.push(`<row r="1" ht="30" customHeight="1">${headers.map((h,c)=>`<c r="${colName(c)}1" s="1" t="inlineStr"><is><t>${xml(h)}</t></is></c>`).join('')}</row>`);
  rows.forEach((row,rIndex)=>{
    const r=rIndex+2;
    const style=(rIndex%2===0)?5:6;
    sheetRows.push(`<row r="${r}" ht="22" customHeight="1">${row.map((v,c)=>`<c r="${colName(c)}${r}" s="${c===3?7:style}" t="inlineStr"><is><t>${xml(v)}</t></is></c>`).join('')}</row>`);
  });
  return `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr><dimension ref="${maxRef}"/>
<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/><selection pane="bottomLeft" activeCell="A2" sqref="A2"/></sheetView></sheetViews>
<sheetFormatPr defaultRowHeight="15"/><cols>${widths.map((w,c)=>`<col min="${c+1}" max="${c+1}" width="${w}" customWidth="1"/>`).join('')}</cols>
<sheetData>${sheetRows.join('')}</sheetData><autoFilter ref="A1:J${rows.length+1}"/><pageMargins left="0.25" right="0.25" top="0.5" bottom="0.5" header="0.2" footer="0.2"/><pageSetup orientation="landscape" fitToWidth="1" fitToHeight="0" paperSize="9"/><sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>
</worksheet>`;
}

function summaryWorksheet() {
  const rows=assignment.rows;
  const count=(filter)=>rows.filter(filter).length;
  const metrics=[
    ['SSC DOOR OPENING / CLOSING HISTORY SUMMARY',''],
    ['Report Period','06/12/2026 to 07/12/2026'],
    ['Total opening records',count(r=>r.eventType==='OPENING')],
    ['Total closing records',count(r=>r.eventType==='CLOSING')],
    ['Total MALL records',count(r=>r.group==='MALL')],
    ['Total HYPER records',count(r=>r.group==='HYPER')],
    ['06/12/2026 records',count(r=>r.date==='06/12/2026')],
    ['07/12/2026 records',count(r=>r.date==='07/12/2026')],
  ];
  let out=`<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0"/></sheetViews><sheetFormatPr defaultRowHeight="18"/><cols><col min="1" max="1" width="31" customWidth="1"/><col min="2" max="2" width="18" customWidth="1"/></cols><sheetData><row r="1" ht="32" customHeight="1"><c r="A1" s="1" t="inlineStr"><is><t>SSC DOOR OPENING / CLOSING HISTORY SUMMARY</t></is></c></row>`;
  for(let i=1;i<metrics.length;i++){
    const r=i+1; out+=`<row r="${r}" ht="22" customHeight="1"><c r="A${r}" s="5" t="inlineStr"><is><t>${xml(metrics[i][0])}</t></is></c><c r="B${r}" s="5" t="inlineStr"><is><t>${xml(metrics[i][1])}</t></is></c></row>`;
  }
  out+='</sheetData><pageMargins left="0.25" right="0.25" top="0.5" bottom="0.5" header="0.2" footer="0.2"/><pageSetup orientation="landscape" fitToWidth="1" fitToHeight="1" paperSize="9"/></worksheet>';
  return out;
}

const mallRows=assignment.rows.filter(r=>r.group==='MALL').map(r=>[r.date,r.group,r.level,r.location,r.doorId,r.qrId,r.eventType,r.staffName,r.badge,r.time]);
const hyperRows=assignment.rows.filter(r=>r.group==='HYPER').map(r=>[r.date,r.group,r.level,r.location,r.doorId,r.qrId,r.eventType,r.staffName,r.badge,r.time]);

const contentTypes=`<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet3.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>`;
const rootRels=`<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>`;
const workbook=`<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="MALL" sheetId="1" r:id="rId1"/><sheet name="HYPER" sheetId="2" r:id="rId2"/><sheet name="SUMMARY" sheetId="3" r:id="rId3"/></sheets></workbook>`;
const workbookRels=`<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet3.xml"/><Relationship Id="rId4" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>`;
const styles=`<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font></fonts><fills count="4"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF2F5596"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFF2F6FC"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom style="thin"><color rgb="FFD9E2F3"/></bottom><diagonal/></border></borders><cellXfs count="8"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="3" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf></cellXfs></styleSheet>`;

const entries=[
 ['[Content_Types].xml',contentTypes],['_rels/.rels',rootRels],['xl/workbook.xml',workbook],['xl/_rels/workbook.xml.rels',workbookRels],['xl/styles.xml',styles],['xl/worksheets/sheet1.xml',worksheet(mallRows,'MALL')],['xl/worksheets/sheet2.xml',worksheet(hyperRows,'HYPER')],['xl/worksheets/sheet3.xml',summaryWorksheet()] 
];
fs.writeFileSync(output,zip(entries));
console.log(JSON.stringify({file:require('node:path').resolve(output),sizeBytes:fs.statSync(output).size,mallRows:mallRows.length,hyperRows:hyperRows.length,summary:assignment.totals},null,2));
