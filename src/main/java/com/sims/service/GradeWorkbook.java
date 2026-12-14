package com.sims.service;

import java.io.*;
import java.util.*;
import java.util.zip.*;
import javax.xml.XMLConstants;
import javax.xml.parsers.DocumentBuilderFactory;
import org.w3c.dom.*;

/** Reads the bounded, single-sheet grade import format without evaluating formulas. */
public final class GradeWorkbook {
    private static final int MAX=4*1024*1024;
    private static GradeService.Rejected invalid(){return new GradeService.Rejected(400,"Invalid XLSX workbook. Use the supplied template and plain cell values.");}
    private static Document xml(byte[] data)throws Exception{
        var f=DocumentBuilderFactory.newInstance();f.setNamespaceAware(true);f.setFeature(XMLConstants.FEATURE_SECURE_PROCESSING,true);f.setFeature("http://apache.org/xml/features/disallow-doctype-decl",true);f.setAttribute(XMLConstants.ACCESS_EXTERNAL_DTD,"");f.setAttribute(XMLConstants.ACCESS_EXTERNAL_SCHEMA,"");f.setExpandEntityReferences(false);return f.newDocumentBuilder().parse(new ByteArrayInputStream(data));
    }
    private static NodeList nodes(Element e,String name){return e.getElementsByTagNameNS("*",name);}
    private static String value(Element e,String tag){NodeList l=nodes(e,tag);return l.getLength()==0?"":l.item(0).getTextContent();}
    private static String rich(Element e){StringBuilder s=new StringBuilder();NodeList ts=nodes(e,"t");for(int i=0;i<ts.getLength();i++)s.append(ts.item(i).getTextContent());return s.toString();}
    public static List<GradeService.Entry> read(InputStream in)throws GradeService.Rejected{
        try(ZipInputStream zip=new ZipInputStream(in)){
            Map<String,byte[]> parts=new HashMap<>();int total=0,count=0;byte[] buf=new byte[8192];
            for(ZipEntry z;(z=zip.getNextEntry())!=null;){if(++count>100)throw invalid();String name=z.getName();boolean keep=Set.of("xl/workbook.xml","xl/worksheets/sheet1.xml","xl/sharedStrings.xml","xl/_rels/workbook.xml.rels").contains(name);ByteArrayOutputStream b=new ByteArrayOutputStream();int n;while((n=zip.read(buf))!=-1){total+=n;if(total>MAX)throw invalid();if(keep)b.write(buf,0,n);}if(keep&&parts.put(name,b.toByteArray())!=null)throw invalid();}
            Document workbook=xml(parts.get("xl/workbook.xml"));if(workbook.getElementsByTagNameNS("*","sheet").getLength()!=1)throw invalid();
            Element sheet=(Element)workbook.getElementsByTagNameNS("*","sheet").item(0);String rid=sheet.getAttributeNS("http://schemas.openxmlformats.org/officeDocument/2006/relationships","id");
            Document rel=xml(parts.get("xl/_rels/workbook.xml.rels"));NodeList rs=rel.getElementsByTagNameNS("*","Relationship");boolean linked=false;for(int i=0;i<rs.getLength();i++){Element e=(Element)rs.item(i);if(e.getAttribute("Id").equals(rid)&&Set.of("worksheets/sheet1.xml","/xl/worksheets/sheet1.xml").contains(e.getAttribute("Target"))&&!e.getAttribute("TargetMode").equals("External"))linked=true;}if(!linked)throw invalid();
            List<String> strings=new ArrayList<>();if(parts.containsKey("xl/sharedStrings.xml")){NodeList si=xml(parts.get("xl/sharedStrings.xml")).getElementsByTagNameNS("*","si");for(int i=0;i<si.getLength();i++)strings.add(rich((Element)si.item(i)));}
            NodeList rows=xml(parts.get("xl/worksheets/sheet1.xml")).getElementsByTagNameNS("*","row");if(rows.getLength()<2||rows.getLength()>201)throw invalid();List<GradeService.Entry> out=new ArrayList<>();
            for(int i=0;i<rows.getLength();i++){
                Element row=(Element)rows.item(i);int rn=Integer.parseInt(row.getAttribute("r"));if(i==0&&rn!=1)throw invalid();String[] v={"","","",""};boolean[] seen=new boolean[4];NodeList cells=nodes(row,"c");
                for(int j=0;j<cells.getLength();j++){Element cell=(Element)cells.item(j);String ref=cell.getAttribute("r"),type=cell.getAttribute("t");if(!ref.matches("[A-D]"+rn)||nodes(cell,"f").getLength()!=0)throw invalid();int col=ref.charAt(0)-'A';if(seen[col])throw invalid();seen[col]=true;String val=value(cell,"v");v[col]=switch(type){case "inlineStr"->rich(cell);case "s"->strings.get(Integer.parseInt(val));case "", "n", "str"->val;default->throw invalid();};}
                if(i==0){if(!Arrays.equals(v,new String[]{"student_id","course_id","score","remark"}))throw invalid();}else if(!Arrays.stream(v).allMatch(String::isBlank))out.add(GradeService.entry(v[0].strip(),v[1].strip(),v[2].strip(),v[3]));
            }if(out.isEmpty())throw invalid();return out;
        }catch(GradeService.Rejected e){throw e;}catch(Exception e){throw invalid();}
    }
}
