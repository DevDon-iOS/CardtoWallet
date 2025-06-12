package com.cardtowallet.server;

import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.logging.Logger;

@RestController
@RequestMapping("/api")
public class PassSigningController {

    private static final Logger logger = Logger.getLogger(PassSigningController.class.getName());

    @PostMapping("/sign")
    public ResponseEntity<byte[]> signManifest(@RequestBody byte[] manifest) {
        logger.info("🟢 [Server] signManifest() called. Received manifest size: " + manifest.length + " bytes");

        byte[] signature;
        try {
            ProcessBuilder pb = new ProcessBuilder(
                    "openssl", "smime", "-binary", "-sign",
                    "-signer", "src/main/resources/certs/pass_certificate.pem",
                    "-inkey", "src/main/resources/certs/key.pem",
                    "-certfile", "src/main/resources/certs/apple_WWDR.pem",
                    "-outform", "DER"
            );

            logger.info("Starting OpenSSL signing process");
            Process process = pb.start();

            try (var os = process.getOutputStream()) {
                os.write(manifest);
                os.flush();
                logger.info("Manifest successfully written to OpenSSL stdin");
            }

            try (var is = process.getInputStream()) {
                signature = is.readAllBytes();
                logger.info("Signature successfully read from OpenSSL stdout. Size: " + signature.length + " bytes");
            }

            int exitCode = process.waitFor();
            logger.info("OpenSSL process exited with code: " + exitCode);
            if (exitCode != 0) {
                throw new RuntimeException("OpenSSL process failed with code " + exitCode);
            } else {
                logger.info("✅ OpenSSL signing completed successfully");
            }

        } catch (Exception e) {
            logger.severe("Signature generation failed: " + e.getMessage());
            throw new RuntimeException("Signature generation failed", e);
        }

        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_TYPE, MediaType.APPLICATION_OCTET_STREAM_VALUE)
                .body(signature);
    }
}