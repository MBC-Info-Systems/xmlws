# 운영 서버 설치 (Windows Server 2016)

옛 IIS xmlws(WebService2.asmx)를 대신할 톰캣 서버를 처음 세우는 순서다. 개발 컨테이너와 같은 구성으로 맞춘다.

| 항목 | 설치 파일 | 설치 위치 |
|---|---|---|
| JDK | Amazon Corretto 21.0.13.1.2 **MSI** | `C:\Program Files\Amazon Corretto\jdk21.0.13_1` (기본값) |
| WAS | Apache Tomcat 11.0.29 **서비스 설치 프로그램(.exe)** | `D:\Tomcat11` |
| JDBC | ojdbc11 23.26.4 (`docker/ojdbc11.jar`) | `D:\Tomcat11\lib` |
| 앱 | `dist/ROOT.war` (`./make.sh` 로 만든 것) | `D:\Tomcat11\webapps\ROOT.war` |

톰캣은 공식 MSI 가 없다. Apache 가 내는 Windows 설치본은 `.exe`(서비스 등록까지 해 주는 설치 마법사) 하나뿐이라 그것을 쓴다.
D 드라이브가 없으면 `D:` 를 `C:` 로 바꿔 따라 한다. 명령은 **관리자 PowerShell** 에서 실행한다.

## 1. 내려받기

서버가 인터넷에 닿으면 그대로 실행한다. 안 닿으면 PC 에서 받아 `D:\install` 에 복사한 뒤 해시 확인부터 한다.

```powershell
New-Item -ItemType Directory -Force D:\install | Out-Null
cd D:\install
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'
Invoke-WebRequest https://corretto.aws/downloads/resources/21.0.13.1.2/amazon-corretto-21.0.13.1.2-windows-x64.msi -OutFile corretto-21.msi
Invoke-WebRequest https://archive.apache.org/dist/tomcat/tomcat-11/v11.0.29/bin/apache-tomcat-11.0.29.exe -OutFile apache-tomcat-11.0.29.exe

# 해시가 아래 값과 같아야 한다
(Get-FileHash corretto-21.msi -Algorithm SHA256).Hash             # FD52D8BBC21F715E0F865F468F3420170A7BC3EDF16AAB0BAEB630A3A432DFF3
(Get-FileHash apache-tomcat-11.0.29.exe -Algorithm SHA512).Hash   # F5AC57D96A67D398D6A40A5737CA45A7DFCE63D3C36ADB4C7792B48ACA0185AB1320EE8241E00C76E9BB76C76E01AC18C5563AC18BEFC7BFEC2AEE3769671209
```

- Windows Server 2016 의 PowerShell 5.1 은 기본이 TLS 1.0 이라 `SecurityProtocol` 줄이 없으면 다운로드가 실패한다.
- Corretto MSI 파일명에는 `-jdk` 가 없다(`…-windows-x64-jdk.msi` 는 없는 주소, 403).

## 2. JDK 설치 (Corretto MSI)

`corretto-21.msi` 를 더블클릭해 **기본값 그대로** 끝까지 진행한다. 기능 3개(Corretto JDK, 환경변수 JAVA_HOME·PATH, 레지스트리 키)가 모두 켜진 상태가 기본이다 —
톰캣 설치 프로그램은 이 레지스트리 키로 JDK 를 자동으로 찾는다.

조용히 설치하려면:

```powershell
msiexec /i D:\install\corretto-21.msi /qn /l*v D:\install\corretto-install.log
```

새 PowerShell 창을 열어 확인한다(환경변수는 새 창부터 적용).

```powershell
java -version        # "Corretto-21.0.13.1.2" 가 보여야 한다
$env:JAVA_HOME       # C:\Program Files\Amazon Corretto\jdk21.0.13_1
```

## 3. 톰캣 설치 (서비스 설치 프로그램)

`apache-tomcat-11.0.29.exe` 를 실행해 화면마다 아래처럼 고른다.

| 화면 | 설정 |
|---|---|
| Choose Components | **Core**, **Service Startup** 만 체크. Native·Start Menu 는 상관없음. **Documentation·Manager·Host Manager·Examples 는 해제**(관리 화면이 열려 있게 되므로) |
| Configuration | Server Shutdown Port `8005`(그대로), **HTTP/1.1 Connector Port `80`**, Windows Service Name `Tomcat11`, 관리자 사용자/비밀번호는 **비워 둔다** |
| Java Virtual Machine | `C:\Program Files\Amazon Corretto\jdk21.0.13_1` (자동으로 채워진 값 확인) |
| Choose Install Location | `D:\Tomcat11` |
| 마침 | Run Apache Tomcat·Show Readme **해제** (드라이버·설정을 넣고 띄운다) |

설치가 끝나면 이어서:

```powershell
# JDBC 드라이버는 WEB-INF/lib 가 아니라 톰캣 lib 에 둔다(톰캣 커넥션 풀이 거기서만 찾는다)
Copy-Item D:\install\ojdbc11.jar D:\Tomcat11\lib\

# 설치본에 딸린 기본 ROOT 앱은 지운다(6단계에서 우리 ROOT.war 로 대신한다)
Remove-Item D:\Tomcat11\webapps\ROOT -Recurse -Force

# 자동 시작, 메모리, 로캘·시간대
cd D:\Tomcat11\bin
.\tomcat11.exe //US//Tomcat11 --Startup=auto --JvmMs=256 --JvmMx=512 `
  ++JvmOptions="-Duser.language=ko;-Duser.country=KR;-Duser.timezone=Asia/Seoul"
```

- `ojdbc11.jar` 는 저장소의 `docker/ojdbc11.jar` 를 `D:\install` 에 복사해 둔 것이다.
- 마지막 명령 대신 화면으로 해도 된다: `D:\Tomcat11\bin\tomcat11w.exe //ES//Tomcat11` → General 탭 Startup type `Automatic`, Java 탭 Java Options 맨 아래에 세 줄(`-Duser.language=ko`, `-Duser.country=KR`, `-Duser.timezone=Asia/Seoul`) 추가, Initial memory pool `256`, Maximum memory pool `512`.
- `-Duser.language=ko` 가 없으면 DB 오류가 `<Error>` 로 나갈 때 메시지가 영어로 바뀐다. `-Duser.timezone` 은 날짜 칼럼을 `+09:00` 으로 내보내는 기준이다.
- **Configuration 화면의 HTTP 포트를 안 바꾸고 넘기면 8080 으로 설치된다**(첫 설치 때 실제로 겪음: `http://localhost/` 가 `ERR_CONNECTION_REFUSED`, `:8080` 은 열림). 그랬다면 4단계대로 80 으로 바꾼다.
- **JDK 를 올릴 때(새 Corretto MSI)** 는 옛 폴더가 지워지므로 `tomcat11w.exe` Java 탭의 'Java Virtual Machine'(`jvm.dll` 경로)도 새 폴더로 바꾼다. 서비스는 JAVA_HOME 이 아니라 이 경로를 쓴다 — 안 바꾸면 다음 기동에 실패한다.

## 4. 포트(80)와 방화벽

옛 IIS 와 같은 주소로 받으려면 80 으로 연다. 3단계에서 80 을 넣었으면 방화벽만 연다. 아니면 `D:\Tomcat11\conf\server.xml` 의 HTTP Connector 한 곳을 고친다.

```powershell
# 80 을 다른 프로그램(IIS 등)이 쓰고 있지 않은지 먼저 본다 - 아무것도 안 나와야 한다
Get-NetTCPConnection -State Listen -LocalPort 80 -ErrorAction SilentlyContinue
Copy-Item D:\Tomcat11\conf\server.xml D:\Tomcat11\conf\server.xml.bak
(Get-Content D:\Tomcat11\conf\server.xml -Raw) -replace '<Connector port="8080"', '<Connector port="80"' |
  Set-Content D:\Tomcat11\conf\server.xml -Encoding UTF8
Restart-Service Tomcat11
```

결과가 아래 모양이면 된다.

```xml
<Connector port="80" protocol="HTTP/1.1"
           connectionTimeout="20000"
           redirectPort="8443" />
```

```powershell
New-NetFirewallRule -DisplayName "XMLWS HTTP 80" -Direction Inbound -Protocol TCP -LocalPort 80 -Action Allow
```

방화벽 규칙이 없으면 서버 안의 `localhost` 로는 열리는데 다른 PC 에서는 안 열린다. 80 을 IIS 가 아직 쓰고 있으면 톰캣이 못 뜬다(같은 서버에 IIS 가 있다면 먼저 멈춘다).

## 5. DB 연결 확인

```powershell
Test-NetConnection <인사DB IP> -Port 1521    # TcpTestSucceeded : True 여야 한다
```

False 면 서버 → DB 방화벽부터 요청한다. 앱 배포 전에 확인해 두면 장애 원인을 하나 줄인다.

## 6. 배포 (처음과 업데이트 모두 같다)

개발 컨테이너에서 `./make.sh` → `dist/ROOT.war` 를 만들어 서버로 옮긴다. 이 WAR 에는 DB 비밀번호가 들어 있으니 메일·공유폴더에 남기지 않는다.

```powershell
Stop-Service Tomcat11
Remove-Item D:\Tomcat11\webapps\ROOT -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item D:\Tomcat11\webapps\ROOT.war -Force -ErrorAction SilentlyContinue
Copy-Item D:\install\ROOT.war D:\Tomcat11\webapps\
Start-Service Tomcat11
```

- 풀린 `ROOT` 폴더를 먼저 지운다. 남겨 두면 옛 파일로 뜰 수 있다.
- DB 비밀번호·허용 IP(`XMLWS_ALLOW_NETS`)를 바꿀 때도 `.env` 수정 → `./make.sh` → 같은 순서로 다시 배포한다.

## 7. 확인

서버에서 브라우저로:

| 주소 | 기대 결과 |
|---|---|
| `http://localhost/` | 404 `Not Found`(메서드 목록은 공개하지 않음) |
| `http://localhost/GetDept` | `<XmlDataA>` 로 시작하는 XML |
| `http://localhost/WebService2.asmx/GetDept` | 위와 같음(옛 주소 호환) |

`<Error>` 가 나오면 `D:\Tomcat11\logs\catalina.*.log` 에 원인이 남는다. 화면이 아예 안 뜨면 같은 로그에서 기동 오류를 본다.

## 8. 전환

1. 다른 PC 에서 `http://<새 서버 IP>/GetDept` 가 열리는지 확인한다.
2. 받는 쪽(스피드게이트·KT·FMC·MAM 등)이 부르는 도메인 `xmlws.mbc.co.kr` 의 DNS 를 새 서버 IP 로 바꾼다.
3. 받는 쪽 동작을 확인한 뒤 옛 IIS 사이트를 멈춘다(바로 지우지 않고 되돌릴 수 있게 둔다).
