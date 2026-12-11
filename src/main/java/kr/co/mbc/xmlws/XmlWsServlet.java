package kr.co.mbc.xmlws;

import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import javax.naming.InitialContext;
import javax.sql.DataSource;
import java.io.IOException;
import java.io.PrintWriter;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.logging.Level;
import java.util.logging.Logger;

/**
 * 옛 IIS xmlws(ASP.NET WebService2.asmx)를 대신한다.
 * /WebService2.asmx/GetDept 또는 /GetDept 처럼 마지막 경로가 메서드 이름이다.
 * 응답은 .NET DataSet.WriteXml 결과와 같은 모양(XmlDataA > XmlDataB > 칼럼)으로 맞춘다 - 받는 쪽(스피드게이트·FMC 등)이 이 모양을 파싱한다.
 */
@WebServlet(urlPatterns = "/*")
public class XmlWsServlet extends HttpServlet {

    private static final Logger LOG = Logger.getLogger(XmlWsServlet.class.getName());
    private static final String NL = "\r\n";   // 원본은 Windows(IIS) 응답이라 CRLF
    private static final DateTimeFormatter DT = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ssXXX");

    private record Method(String ds, String sql) {}

    // 원본 WebService1.cs 의 SQL 그대로(SCOTT 동의어 대신 MAINT 뷰 직접). GetPic1/GetPic2 는 원본에서도 주석 처리돼 없고, GetMeetingRoom(그룹웨어 DB)은 이관 대상에서 뺐다.
    private static final Map<String, Method> METHODS = new LinkedHashMap<>();
    static {
        METHODS.put("GetDept",   new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_SPEEDGATE_DEPT"));
        METHODS.put("GetEmp",    new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_SPEEDGATE_EMP1"));
        METHODS.put("GetEmp2",   new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_SPEEDGATE_EMP2"));
        METHODS.put("GetKTEmp",  new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_KTCOP_EMP1"));
        METHODS.put("GetKTEmp2", new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_KTCOP_EMP2"));
        METHODS.put("GetFMC",    new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_FMC_EMP1"));
        METHODS.put("GetEPEmp",  new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_GETEPEMP"));
        METHODS.put("GetMAM",    new Method("jdbc/xmlws", "SELECT * FROM MAINT.V_MAM_EMP"));
    }

    private String[] allowNets = new String[0];

    @Override
    public void init() {
        String v = getServletContext().getInitParameter("xmlws.allow.nets");
        if (v != null && !v.isBlank() && !v.contains("${")) {
            allowNets = v.trim().split("\\s*,\\s*");
        }
    }

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        handle(req, resp);
    }

    // 원본 Web.Config 가 HttpGet·HttpPost 를 둘 다 열어 두었다.
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        handle(req, resp);
    }

    private void handle(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        if (!allowed(req.getRemoteAddr())) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN);
            return;
        }
        String path = req.getPathInfo() == null ? "" : req.getPathInfo();
        String name = path.substring(path.lastIndexOf('/') + 1);
        String soap = null;
        if (name.isEmpty() || name.toLowerCase().endsWith(".asmx")) {
            // 옛 exe 는 웹 참조(SOAP)로 .asmx 자체에 POST 하고 메서드 이름은 SOAPAction·본문에 싣는다
            String[] sm = soapMethod(req);
            if (sm != null) {
                name = sm[0];
                soap = sm[1];
            } else if (req.getParameter("op") != null) {
                name = req.getParameter("op");
            } else {
                testPage(resp);
                return;
            }
        }
        Method m = find(name);
        if (m == null) {
            // ASMX 가 없는 메서드에 돌려주던 것과 같은 500 + 문구
            resp.setStatus(HttpServletResponse.SC_INTERNAL_SERVER_ERROR);
            resp.setContentType("text/plain; charset=utf-8");
            resp.getWriter().write("System.InvalidOperationException: " + name + " 웹 서비스 메서드 이름이 잘못되었습니다." + NL);
            return;
        }

        String body;
        try {
            body = query(m);
        } catch (Exception e) {
            LOG.log(Level.WARNING, "xmlws " + name + " 실패", e);
            String msg = e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage().trim();
            body = "<Error>" + esc(msg) + "</Error>" + NL;
        }
        resp.setHeader("Cache-Control", "private, max-age=0");
        PrintWriter w = resp.getWriter();
        if (soap != null) {
            String mn = canonical(name);
            resp.setContentType((soap.equals(SOAP12) ? "application/soap+xml" : "text/xml") + "; charset=utf-8");
            w.write("<?xml version=\"1.0\" encoding=\"utf-8\"?>");
            w.write("<soap:Envelope xmlns:soap=\"" + soap + "\" xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\""
                    + " xmlns:xsd=\"http://www.w3.org/2001/XMLSchema\"><soap:Body>");
            w.write("<" + mn + "Response xmlns=\"http://tempuri.org/\"><" + mn + "Result>");
            // 결과 루트(XmlDataA·Error)는 네임스페이스가 없으므로 기본 네임스페이스를 끊는다(.NET 과 같음)
            w.write(body.replaceFirst("^<(XmlDataA|Error)", "<$1 xmlns=\"\""));
            w.write("</" + mn + "Result></" + mn + "Response></soap:Body></soap:Envelope>");
            return;
        }
        resp.setContentType("text/xml; charset=utf-8");
        w.write("<?xml version=\"1.0\" encoding=\"utf-8\"?>" + NL);
        w.write(body);
    }

    private static final String SOAP11 = "http://schemas.xmlsoap.org/soap/envelope/";
    private static final String SOAP12 = "http://www.w3.org/2003/05/soap-envelope";
    private static final Pattern BODY_METHOD = Pattern.compile("<(?:[\\w.-]+:)?Body[^>]*>\\s*<(?:[\\w.-]+:)?([\\w]+)");
    private static final Pattern CT_ACTION = Pattern.compile("action\\s*=\\s*\"?([^\";]+)");

    // SOAP 요청이면 {메서드 이름, 봉투 네임스페이스}, 아니면 null. 이름은 SOAPAction(1.1)·Content-Type action(1.2)·본문 첫 요소 순으로 찾는다.
    private static String[] soapMethod(HttpServletRequest req) throws IOException {
        if (!"POST".equals(req.getMethod())) return null;
        String ct = req.getContentType() == null ? "" : req.getContentType().toLowerCase();
        boolean v12 = ct.startsWith("application/soap+xml");
        String action = req.getHeader("SOAPAction");
        if (v12) {
            Matcher a = CT_ACTION.matcher(req.getContentType());
            if (a.find()) action = a.group(1);
        }
        String name = null;
        if (action != null) {
            action = action.replace("\"", "").trim();
            name = action.substring(action.lastIndexOf('/') + 1);
        }
        if ((name == null || name.isEmpty()) && (v12 || ct.startsWith("text/xml"))) {
            byte[] buf = req.getInputStream().readNBytes(65536);
            Matcher b = BODY_METHOD.matcher(new String(buf, StandardCharsets.UTF_8));
            if (b.find()) name = b.group(1);
        }
        if (name == null || name.isEmpty()) return null;
        return new String[] {name, v12 ? SOAP12 : SOAP11};
    }

    private static String canonical(String name) {
        for (String k : METHODS.keySet()) {
            if (k.equalsIgnoreCase(name)) return k;
        }
        return name;
    }

    // 옛 ASMX 도움말 페이지처럼 메서드 목록과 [호출] 버튼을 보여 준다.
    private static void testPage(HttpServletResponse resp) throws IOException {
        StringBuilder h = new StringBuilder();
        h.append("<!DOCTYPE html><html lang=\"ko\"><head><meta charset=\"utf-8\"><title>xmlws</title><style>")
         .append("body{font-family:'맑은 고딕',sans-serif;margin:24px;color:#222}h1{font-size:20px;margin:0 0 4px}")
         .append("p{color:#666;font-size:13px;margin:0 0 16px}table{border-collapse:collapse;font-size:14px}")
         .append("th,td{border:1px solid #ddd;padding:7px 12px;text-align:left}th{background:#f3f6fa}")
         .append("code{font-size:13px;color:#444}a.b{display:inline-block;padding:3px 12px;border:1px solid #0d6efd;border-radius:4px;color:#0d6efd;text-decoration:none}")
         .append("a.b:hover{background:#0d6efd;color:#fff}</style></head><body>")
         .append("<h1>xmlws</h1><p>옛 IIS WebService2.asmx 대체. 아래 주소를 그대로 호출하면 XML 이 내려온다.</p>")
         .append("<table><tr><th>메서드</th><th>호출 주소</th><th></th></tr>");
        for (String m : METHODS.keySet()) {
            String url = "/" + m;
            h.append("<tr><td>").append(m).append("</td><td><code>").append(url)
             .append("</code></td><td><a class=\"b\" href=\"").append(url).append("\" target=\"_blank\">호출</a></td></tr>");
        }
        h.append("</table></body></html>");
        resp.setContentType("text/html; charset=utf-8");
        resp.getWriter().write(h.toString());
    }

    private static Method find(String name) {
        for (Map.Entry<String, Method> e : METHODS.entrySet()) {
            if (e.getKey().equalsIgnoreCase(name)) return e.getValue();
        }
        return null;
    }

    private boolean allowed(String ip) {
        if (allowNets.length == 0) return true;
        for (String n : allowNets) {
            if (!n.isEmpty() && ip.startsWith(n)) return true;
        }
        return false;
    }

    private String query(Method m) throws Exception {
        DataSource ds = (DataSource) new InitialContext().lookup("java:comp/env/" + m.ds());
        StringBuilder sb = new StringBuilder(1 << 16);
        try (Connection con = ds.getConnection();
             Statement st = con.createStatement()) {
            st.setFetchSize(500);
            st.setQueryTimeout(60);
            try (ResultSet rs = st.executeQuery(m.sql())) {
                ResultSetMetaData md = rs.getMetaData();
                int n = md.getColumnCount();
                String[] cols = new String[n];
                for (int i = 0; i < n; i++) cols[i] = md.getColumnLabel(i + 1);
                int rows = 0;
                while (rs.next()) {
                    if (rows++ == 0) sb.append("<XmlDataA>").append(NL);
                    sb.append("  <XmlDataB>").append(NL);
                    for (int i = 0; i < n; i++) {
                        String v = value(rs.getObject(i + 1));
                        if (v == null) continue;   // DataSet.WriteXml 은 NULL 칼럼을 아예 쓰지 않는다
                        sb.append("    <").append(cols[i]);
                        if (v.isBlank()) {
                            sb.append(" />");      // 공백뿐인 값은 원본에서 빈 요소로 나간다(XmlDocument 가 공백 노드를 버림)
                        } else {
                            sb.append('>').append(esc(v)).append("</").append(cols[i]).append('>');
                        }
                        sb.append(NL);
                    }
                    sb.append("  </XmlDataB>").append(NL);
                }
                sb.append(rows == 0 ? "<XmlDataA />" : "</XmlDataA>").append(NL);
            }
        }
        return sb.toString();
    }

    private static String value(Object o) {
        if (o == null) return null;
        if (o instanceof BigDecimal b) {
            return b.signum() == 0 ? "0" : b.stripTrailingZeros().toPlainString();
        }
        if (o instanceof Timestamp t) {
            return OffsetDateTime.of(t.toLocalDateTime(), ZoneId.of("Asia/Seoul").getRules().getOffset(t.toLocalDateTime())).format(DT);
        }
        if (o instanceof java.sql.Date d) {
            return value(new Timestamp(d.getTime()));
        }
        return o.toString();
    }

    // 요소 본문 이스케이프(.NET XmlTextWriter 와 같이 & < > 만). XML 에 쓸 수 없는 제어문자는 뺀다.
    private static String esc(String s) {
        StringBuilder b = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '&' -> b.append("&amp;");
                case '<' -> b.append("&lt;");
                case '>' -> b.append("&gt;");
                default -> {
                    if (c >= 0x20 || c == '\t' || c == '\n' || c == '\r') b.append(c);
                }
            }
        }
        return b.toString();
    }
}
