package com.cardtowallet.server;

import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.file.Files;

@RestController
public class CustomCardController {

    @PostMapping("/api/sign")
    public ResponseEntity<byte[]> signPass(@RequestBody byte[] manifestBytes) {
        try {
            System.out.println("[DEBUG] /api/sign called with manifest size: " + manifestBytes.length);
            System.out.println("[DEBUG] Received manifestBytes (first 20 bytes): " + new String(manifestBytes, 0, Math.min(20, manifestBytes.length)));
            File tempDir = new File("temp");
            if (!tempDir.exists()) tempDir.mkdirs();
            System.out.println("[DEBUG] Temp directory created at: " + tempDir.getAbsolutePath());

            File manifestFile = new File(tempDir, "manifest.json");
            File signatureFile = new File(tempDir, "signature");

            try (FileOutputStream fos = new FileOutputStream(manifestFile)) {
                fos.write(manifestBytes);
            }
            System.out.println("[DEBUG] manifest.json written to: " + manifestFile.getAbsolutePath());

            String certPath = "src/main/resources/certs/pass_certificate.pem";
            String keyPath = "src/main/resources/certs/key.pem";
            String appleWWDRPath = "src/main/resources/certs/apple_WWDR.pem";

            System.out.println("[DEBUG] Running OpenSSL with cert: " + certPath + ", key: " + keyPath + ", appleWWDR: " + appleWWDRPath);
            ProcessBuilder pb = new ProcessBuilder(
                "openssl", "smime", "-binary", "-sign",
                "-certfile", appleWWDRPath,
                "-signer", certPath,
                "-inkey", keyPath,
                "-in", manifestFile.getAbsolutePath(),
                "-out", signatureFile.getAbsolutePath(),
                "-outform", "DER"
            );

            pb.redirectErrorStream(true);
            Process process = pb.start();
            System.out.println("[DEBUG] OpenSSL process started...");
            int exitCode = process.waitFor();
            System.out.println("[DEBUG] OpenSSL process exited with code: " + exitCode);
            if (exitCode != 0) {
                process.getInputStream().transferTo(System.out);
                return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                        .body(("OpenSSL signing failed with exit code: " + exitCode).getBytes());
            }

            byte[] signatureBytes = Files.readAllBytes(signatureFile.toPath());
            System.out.println("[DEBUG] signature file successfully read: " + signatureFile.getAbsolutePath());
            System.out.println("[DEBUG] signatureBytes length: " + signatureBytes.length);
            return ResponseEntity.ok()
                    .header(HttpHeaders.CONTENT_TYPE, MediaType.APPLICATION_OCTET_STREAM_VALUE)
                    .body(signatureBytes);

        } catch (Exception e) {
            System.out.println("[ERROR] Exception occurred: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                    .body(("Error: " + e.getMessage()).getBytes());
        }
    }
}