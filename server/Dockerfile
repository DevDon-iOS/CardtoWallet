# 1단계: 빌드용 이미지
FROM gradle:8.2.1-jdk17 AS builder
WORKDIR /app
COPY ./server .
RUN gradle build --no-daemon || cat /app/build/reports/*/*.txt

# 2단계: 실행용 이미지
FROM eclipse-temurin:17-jdk
WORKDIR /app
COPY --from=builder /app/build/libs/*.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]