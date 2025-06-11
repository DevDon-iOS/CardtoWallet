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
            File tempDir = new File("temp");
            if (!tempDir.exists()) tempDir.mkdirs();

            File manifestFile = new File(tempDir, "manifest.json");
            File signatureFile = new File(tempDir, "signature");

            try (FileOutputStream fos = new FileOutputStream(manifestFile)) {
                fos.write(manifestBytes);
            }

            String certPath = "src/main/resources/certs/pass_certificate.pem";
            String keyPath = "src/main/resources/certs/key.pem";
            String appleWWDRPath = "src/main/resources/certs/apple_WWDR.pem";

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
            int exitCode = process.waitFor();

            if (exitCode != 0) {
                return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                        .body(("OpenSSL signing failed with exit code: " + exitCode).getBytes());
            }

            byte[] signatureBytes = Files.readAllBytes(signatureFile.toPath());
            return ResponseEntity.ok()
                    .header(HttpHeaders.CONTENT_TYPE, MediaType.APPLICATION_OCTET_STREAM_VALUE)
                    .body(signatureBytes);

        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                    .body(("Error: " + e.getMessage()).getBytes());
        }
    }
}