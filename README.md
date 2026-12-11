# xmlws

옛 IIS 의 ASP.NET XML 웹서비스(`WebService2.asmx`)를 Java/Tomcat 으로 옮긴 것. 인사 DB 의 부서·사원 뷰를 XML 로 내려 준다.
받는 쪽(스피드게이트·KT·FMC·MAM 등)은 주소와 응답 모양을 바꾸지 않고 그대로 쓴다.

## 호출 주소

경로의 마지막 이름이 메서드다(옛 exe 의 SOAP 호출은 아래 "옛 exe 호환"). 옛 주소(`/WebService2.asmx/GetDept`)와 새 주소(`/GetDept`)가 둘 다 된다. GET·POST 모두 받고, 이름의 대소문자는 가리지 않는다.

| 메서드 | 조회 뷰 (MAINT) |
|---|---|
| `GetDept` | `V_SPEEDGATE_DEPT` |
| `GetEmp` | `V_SPEEDGATE_EMP1` |
| `GetEmp2` | `V_SPEEDGATE_EMP2` |
| `GetKTEmp` | `V_KTCOP_EMP1` |
| `GetKTEmp2` | `V_KTCOP_EMP2` |
| `GetFMC` | `V_FMC_EMP1` |
| `GetEPEmp` | `V_GETEPEMP` |
| `GetMAM` | `V_MAM_EMP` |

### 옛 exe 호환 (SOAP)

옛 exe 는 .NET 웹 참조로 만들어져 주소를 `http://…/WebService2.asmx` 까지만 쓰고 메서드 이름을 요청 안에 싣는다. 끝이 `.asmx` 인 주소(`/misXmlWebService/WebService2.asmx` 등 앞 경로 무관)로 오면 아래 순서로 메서드를 찾아 같은 결과를 낸다.

| 호출 방식 | 메서드 이름을 찾는 곳 | 응답 |
|---|---|---|
| SOAP 1.1 (`text/xml`) | `SOAPAction: "http://tempuri.org/GetEmp"` 헤더, 없으면 본문 `soap:Body` 첫 요소 | 옛 ASMX 와 같은 SOAP 봉투(`GetEmpResponse` > `GetEmpResult` > `XmlDataA xmlns=""`) |
| SOAP 1.2 (`application/soap+xml`) | Content-Type 의 `action=`, 없으면 본문 | 위와 같음(봉투 네임스페이스만 1.2) |
| `?op=GetEmp` | 쿼리 | 경로형과 같은 XML |

- 그 밖에 `/` 또는 `/WebService2.asmx` 를 그냥 열면 메서드 목록과 [호출] 버튼이 있는 테스트 화면이다.
- 옛 서비스의 `GetMeetingRoom`(그룹웨어 DB)은 옮기지 않았다. `GetPic1`·`GetPic2` 는 옛 소스에서도 막혀 있던 메서드다. 셋 다 옛 ASMX 와 같은 500 + 문구로 응답한다.

## 응답 형식

.NET `DataSet.WriteXml` 결과와 같은 모양으로 맞췄다. 받는 쪽 파서가 이 모양에 맞춰져 있으니 바꾸지 않는다.

```xml
<?xml version="1.0" encoding="utf-8"?>
<XmlDataA>
  <XmlDataB>
    <DEPT_CD>...</DEPT_CD>
  </XmlDataB>
</XmlDataA>
```

- NULL 칼럼은 요소를 아예 쓰지 않고, 공백뿐인 값은 `<COL />` 로 쓴다.
- 줄바꿈 CRLF, 들여쓰기 2칸, 날짜는 `yyyy-MM-ddTHH:mm:ss+09:00`, 숫자는 뒤 0 제거.
- 행이 없으면 `<XmlDataA />`, DB 오류는 HTTP 200 + `<Error>메시지</Error>`.

## 구성

| 항목 | 내용 |
|---|---|
| 소스 | `src/main/java/kr/co/mbc/xmlws/XmlWsServlet.java` 하나 (`/*`) |
| 스택 | Java 21 (Amazon Corretto), Tomcat 11.0.29, ojdbc11 (톰캣 `lib`), Maven |
| DB | 인사 DB, MAINT 계정, 읽기 전용 풀 `jdbc/xmlws` (`META-INF/context.xml`) |
| 설정값 | `.env` (커밋 금지) — `.env.example` 참고. `XMLWS_ALLOW_NETS` 에 IP 앞자리를 넣으면 그 대역만 받는다(비우면 모두 허용) |

## 개발

```bash
cp .env.example .env     # 값 채우기 (공개 저장소: .env 는 절대 커밋하지 않는다)
./run.sh                 # 개발 컨테이너 기동 → http://localhost:8085/
./restart.sh             # .java 수정 후 (백그라운드로 실행할 것)
./stop.sh
```

- 개발 컨테이너는 운영과 같은 Tomcat 11.0.29 + Corretto 21 이미지(`Dockerfile`)다. 워크스페이스 컨테이너의 네트워크를 같이 쓰므로, PC 브라우저로 보려면 VS Code **포트 전달에 8085** 를 추가한다.
- 개발 DB = 운영 DB 다. 이 서비스는 조회만 한다(풀도 `defaultReadOnly`).

## 운영 배포

- 운영 WAR 는 반드시 `./make.sh` → `dist/ROOT.war`. `.env` 의 접속 정보를 WAR 의 `context.xml` 에 넣으므로 **비밀번호가 들어 있다** — `dist/` 는 git 제외, 전달 경로에 사본을 남기지 않는다.
- `target/xmlws-dev.war` 는 개발용이다(접속 정보가 없어 운영에서 DB 가 전부 실패한다).
- 운영 서버(Windows Server 2016) 설치와 배포 순서: [docs/deploy-windows.md](docs/deploy-windows.md)

## 이 저장소의 공통 설정

팀 공통 Claude Code 설정(`.claude/`), 이슈 템플릿(`.github/`)은 dev-team 스켈레톤에서 왔다. 처음이면 [ONBOARDING.md](ONBOARDING.md) 를 본다.
