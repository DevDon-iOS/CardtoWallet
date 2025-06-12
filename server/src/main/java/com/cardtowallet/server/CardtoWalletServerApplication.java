package com.cardtowallet.server;

import java.io.IOException;
import java.nio.file.*;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;
import java.security.MessageDigest;
import java.util.Base64;
import java.util.HashMap;
import java.util.Map;
import com.fasterxml.jackson.databind.ObjectMapper;

import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class CardtoWalletServerApplication {

	public static void main(String[] args) {
		SpringApplication.run(CardtoWalletServerApplication.class, args);
	}

}

    @PostMapping("/api/sign")
    public ResponseEntity<byte[]> signManifest(@RequestBody byte[] manifestData) {
        System.out.println("🟢 [Server] /api/sign called");
        System.out.println("🔍 [Server] Received manifest data of length: " + manifestData.length);
        try {
            // 1. 임시 디렉토리 생성
            Path tempDir = Files.createTempDirectory("signing");
            Path manifestPath = tempDir.resolve("manifest.json");
            Path signaturePath = tempDir.resolve("signature");

            // 2. manifest.json 저장
            Files.write(manifestPath, manifestData);
            System.out.println("📄 [Server] Saved manifest.json at: " + manifestPath.toAbsolutePath());

            // 3. OpenSSL로 서명
            Path keyPath = Paths.get("src/main/resources/certs/key.pem").toAbsolutePath();
            System.out.println("🔧 [Server] OpenSSL command: openssl dgst -sha1 -binary -sign " + keyPath + " -out " + signaturePath + " " + manifestPath);
            ProcessBuilder pb = new ProcessBuilder(
                "openssl", "dgst", "-sha1", "-binary", "-sign", keyPath.toString(), "-out", signaturePath.toString(), manifestPath.toString()
            );
            pb.inheritIO();
            Process process = pb.start();
            int exitCode = process.waitFor();
            if (exitCode != 0) {
                System.err.println("❌ [Server] OpenSSL 서명 실패");
                return ResponseEntity.internalServerError().body(null);
            }

            // 4. 서명 결과 반환
            byte[] signatureBytes = Files.readAllBytes(signaturePath);
            System.out.println("📦 [Server] Signature file size: " + signatureBytes.length + " bytes");
            System.out.println("✅ [Server] Returning signature to client.");
            return ResponseEntity.ok()
                    .header(HttpHeaders.CONTENT_TYPE, "application/octet-stream")
                    .body(signatureBytes);

        } catch (Exception e) {
            System.err.println("❌ [Server] Error in /api/sign: " + e.getMessage());
            return ResponseEntity.internalServerError().body(null);
        }
    }

@RestController
class CustomCardController {

    @GetMapping("/api/health")
    public String healthCheck() {
        return "OK";
    }

    @GetMapping("/api/version")
    public String getVersion() {
        return "CardtoWallet Server v1.0.0";
    }

    @GetMapping("/api/generate-pass")
    public ResponseEntity<Resource> generatePass(@RequestParam String brand, @RequestParam String username) {
        try {
            // 1. 임시 작업 디렉토리 생성
            Path tempDir = Files.createTempDirectory("passkit");
            Path workingDir = tempDir.resolve("pass");
            Files.createDirectories(workingDir);

            // 2. template 폴더 경로
            Path templateDir = Paths.get("src/main/resources/passkit", brand.toLowerCase());

            if (!Files.exists(templateDir)) {
                return ResponseEntity.badRequest().body(null);
            }

            // 3. 템플릿 전체 복사
            Files.walk(templateDir).forEach(source -> {
                try {
                    Path destination = workingDir.resolve(templateDir.relativize(source).toString());
                    if (Files.isDirectory(source)) {
                        Files.createDirectories(destination);
                    } else {
                        Files.copy(source, destination, StandardCopyOption.REPLACE_EXISTING);
                    }
                } catch (IOException e) {
                    throw new RuntimeException("복사 중 오류 발생", e);
                }
            });

            // 4. pass.json 수정
            Path passJsonPath = workingDir.resolve("pass.json");
            String originalJson = Files.readString(passJsonPath);
            // 멤버십 번호 4자리씩 하이픈으로 포맷팅
            String formattedUsername = username.replaceAll("(.{4})(?!$)", "$1-");
            String updatedJson = originalJson
                    .replace("{{brand}}", brand)
                    .replace("{{username}}", formattedUsername);
            Files.writeString(passJsonPath, updatedJson, StandardOpenOption.TRUNCATE_EXISTING);

            // manifest.json 생성
            Map<String, String> fileHashes = new HashMap<>();
            MessageDigest digest = MessageDigest.getInstance("SHA-1");

            Files.walk(workingDir)
                .filter(Files::isRegularFile)
                .forEach(file -> {
                    try {
                        byte[] fileBytes = Files.readAllBytes(file);
                        byte[] hash = digest.digest(fileBytes);
                        String base64Hash = Base64.getEncoder().encodeToString(hash);
                        fileHashes.put(file.getFileName().toString(), base64Hash);
                    } catch (IOException e) {
                        throw new RuntimeException("manifest.json 생성 중 오류 발생", e);
                    }
                });

            Path manifestPath = workingDir.resolve("manifest.json");
            ObjectMapper mapper = new ObjectMapper();
            mapper.writeValue(manifestPath.toFile(), fileHashes);

            // 4.5 서명 준비 (manifest.json, signature 생성)
            Path signaturePath = workingDir.resolve("signature");

            Path keyPath = Paths.get("src/main/resources/certs/key.pem").toAbsolutePath();

            ProcessBuilder pb = new ProcessBuilder(
                "sh", "-c",
                String.join(" && ",
                    "cd " + workingDir.toAbsolutePath(),
                    "openssl dgst -sha1 -binary -sign " + keyPath + " -out ../signature manifest.json",
                    "cat ../signature > signature"
                )
            );
            pb.inheritIO();
            Process process = pb.start();
            int exitCode = process.waitFor();
            if (exitCode != 0) throw new RuntimeException("OpenSSL 서명 실패");

            // 5. ZIP 생성 (.pkpass)
            Path zipPath = tempDir.resolve("card.pass");
            try (ZipOutputStream zos = new ZipOutputStream(Files.newOutputStream(zipPath))) {
                Files.walk(workingDir).filter(Files::isRegularFile).forEach(path -> {
                    try {
                        ZipEntry entry = new ZipEntry(workingDir.relativize(path).toString());
                        zos.putNextEntry(entry);
                        Files.copy(path, zos);
                        zos.closeEntry();
                    } catch (IOException e) {
                        throw new RuntimeException("ZIP 생성 실패", e);
                    }
                });
            }

            // 6. 파일 응답
            Resource resource = new FileSystemResource(zipPath.toFile());
            return ResponseEntity.ok()
                    .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=card.pkpass")
                    .header(HttpHeaders.CONTENT_TYPE, "application/vnd.apple.pkpass")
                    .body(resource);

        } catch (IOException | InterruptedException e) {
            return ResponseEntity.internalServerError().body(null);
        } catch (Exception e) {
            return ResponseEntity.internalServerError().body(null);
        }
    }
}
