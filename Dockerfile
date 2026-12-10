# 운영과 같은 구성: Tomcat 11.0.29 + Corretto 21.0.13.1.2 + ojdbc11(톰캣 lib)
FROM tomcat:11.0.29-jdk21-temurin

# 이미지의 JDK 만 Corretto 로 바꾼다. JAVA_HOME(/opt/java/openjdk)은 그대로 둔다.
ARG CORRETTO_VERSION=21.0.13.1.2
ARG CORRETTO_SHA256=2aaa2a9a43143b20ff0b28c8d0da27407b97dc40b160d9a2f60a26965815e948
RUN curl -fsSL -o /tmp/jdk.tgz https://corretto.aws/downloads/resources/${CORRETTO_VERSION}/amazon-corretto-${CORRETTO_VERSION}-linux-x64.tar.gz \
 && echo "${CORRETTO_SHA256}  /tmp/jdk.tgz" | sha256sum -c - \
 && rm -rf /opt/java/openjdk && mkdir -p /opt/java/openjdk \
 && tar -xzf /tmp/jdk.tgz -C /opt/java/openjdk --strip-components=1 \
 && rm /tmp/jdk.tgz

# 톰캣 풀이 JNDI 리소스를 만들므로 드라이버는 WEB-INF/lib 가 아니라 컨테이너 lib 에 있어야 한다.
COPY docker/ojdbc11.jar /usr/local/tomcat/lib/

# 워크스페이스 네트워크를 공유한다: 8080~8084·8005·8006 은 다른 프로젝트가 쓴다. 종료 포트는 끄고 SIGTERM 으로 내린다.
RUN sed -i 's/port="8080"/port="8085"/; s/port="8005"/port="-1"/' /usr/local/tomcat/conf/server.xml \
 && rm -rf /usr/local/tomcat/webapps/*

COPY target/xmlws-dev.war /usr/local/tomcat/webapps/ROOT.war
EXPOSE 8085
