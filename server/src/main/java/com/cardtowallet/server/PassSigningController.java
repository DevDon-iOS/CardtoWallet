package com.example.cardtowallet.controller;

import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api")
public class PassSigningController {

    @PostMapping("/sign")
    public ResponseEntity<byte[]> signManifest(@RequestBody byte[] manifest) {
        // OpenSSL을 통한 실제 서명 로직
        byte[] signature;
        try {
            ProcessBuilder pb = new ProcessBuilder(
                "openssl", "smime", "-binary", "-sign",
                "-signer", "src/main/resources/certs/pass_certificate.pem",
                "-inkey", "src/main/resources/certs/key.pem",
                "-certfile", "src/main/resources/certs/apple_WWDR.pem",
                "-outform", "DER"
            );

            Process process = pb.start();

            // manifest.json -> openssl stdin
            try (var os = process.getOutputStream()) {
                os.write(manifest);
                os.flush();
            }

            // openssl stdout -> signature
            try (var is = process.getInputStream()) {
                signature = is.readAllBytes();
            }

            int exitCode = process.waitFor();
            if (exitCode != 0) {
                throw new RuntimeException("OpenSSL process failed with code " + exitCode);
            }

        } catch (Exception e) {
            throw new RuntimeException("Signature generation failed", e);
        }

        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_TYPE, MediaType.APPLICATION_OCTET_STREAM_VALUE)
                .body(signature);
    }
}