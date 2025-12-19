package com.cardtowallet.server;

import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.util.logging.Logger;
import java.nio.file.*;
import java.util.zip.*;
import java.io.*;

@RestController
@RequestMapping("/api/pkpass")
public class PassSigningController {

    private static final Logger logger = Logger.getLogger(PassSigningController.class.getName());

    @PostMapping("/sign")
    public ResponseEntity<byte[]> signManifest(@RequestBody byte[] pkpassZip) {
        logger.info("🟢 [Server] signManifest() called. Received pkpass size: " + pkpassZip.length + " bytes");
        Path tempDir = null;
        try {
            // Create temp dir
            tempDir = Files.createTempDirectory("pkpass");
            Path unsignedPkpass = tempDir.resolve("unsigned.pkpass");
            Files.write(unsignedPkpass, pkpassZip);

            // Unzip unsigned.pkpass into tempDir
            try (ZipInputStream zis = new ZipInputStream(new FileInputStream(unsignedPkpass.toFile()))) {
                ZipEntry entry;
                while ((entry = zis.getNextEntry()) != null) {
                    Path filePath = tempDir.resolve(entry.getName());
                    if (entry.isDirectory()) {
                        Files.createDirectories(filePath);
                    } else {
                        Files.createDirectories(filePath.getParent());
                        try (OutputStream os = Files.newOutputStream(filePath)) {
                            zis.transferTo(os);
                        }
                    }
                    zis.closeEntry();
                }
            }

            // Read manifest.json
            Path manifestPath = tempDir.resolve("manifest.json");
            byte[] manifestBytes = Files.readAllBytes(manifestPath);

            // Get cert paths from env
            String certPath = System.getenv("PASS_CERT_PATH");
            String keyPath = System.getenv("PASS_KEY_PATH");
            String wwdrPath = System.getenv("APPLE_WWDR_PATH");
            if (certPath == null || keyPath == null || wwdrPath == null) {
                throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Certificate environment variables not set");
            }

            // OpenSSL sign manifest.json
            ProcessBuilder pb = new ProcessBuilder(
                    "openssl", "smime", "-binary", "-sign",
                    "-signer", certPath,
                    "-inkey", keyPath,
                    "-certfile", wwdrPath,
                    "-outform", "DER"
            );
            pb.redirectErrorStream(false);
            Process process = pb.start();
            // Write manifest to stdin
            try (OutputStream os = process.getOutputStream()) {
                os.write(manifestBytes);
                os.flush();
            }
            // Read signature from stdout, error from stderr
            ByteArrayOutputStream sigOut = new ByteArrayOutputStream();
            ByteArrayOutputStream errOut = new ByteArrayOutputStream();
            Thread t1 = new Thread(() -> { try (InputStream is = process.getInputStream()) { is.transferTo(sigOut); } catch (IOException e) {} });
            Thread t2 = new Thread(() -> { try (InputStream es = process.getErrorStream()) { es.transferTo(errOut); } catch (IOException e) {} });
            t1.start(); t2.start();
            int exitCode = process.waitFor();
            t1.join(); t2.join();
            byte[] signature = sigOut.toByteArray();
            String stderrOutput = errOut.toString();
            if (exitCode != 0) {
                throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, stderrOutput);
            }
            logger.info("✅ OpenSSL signing completed successfully. Signature size: " + signature.length + " bytes");

            // Write signature to file
            Path signaturePath = tempDir.resolve("signature");
            Files.write(signaturePath, signature);

            // Zip all files in tempDir into signed.pkpass
            Path signedPkpass = tempDir.resolve("signed.pkpass");
            try (ZipOutputStream zos = new ZipOutputStream(new FileOutputStream(signedPkpass.toFile()))) {
                Files.walk(tempDir)
                        .filter(path -> !Files.isDirectory(path) && !path.equals(signedPkpass) && !path.equals(unsignedPkpass))
                        .forEach(path -> {
                            try {
                                String entryName = tempDir.relativize(path).toString();
                                zos.putNextEntry(new ZipEntry(entryName));
                                Files.copy(path, zos);
                                zos.closeEntry();
                            } catch (IOException e) {
                                throw new UncheckedIOException(e);
                            }
                        });
            }

            // Read signed pkpass as bytes
            byte[] signedBytes = Files.readAllBytes(signedPkpass);
            logger.info("✅ Signed pkpass generated. Size: " + signedBytes.length + " bytes");

            return ResponseEntity.ok()
                    .header(HttpHeaders.CONTENT_TYPE, "application/vnd.apple.pkpass")
                    .body(signedBytes);
        } catch (ResponseStatusException rse) {
            throw rse;
        } catch (Exception e) {
            logger.severe("Pass signing failed: " + e.getMessage());
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Pass signing failed: " + e.getMessage());
        } finally {
            // Clean up tempDir
            if (tempDir != null) {
                try {
                    Files.walk(tempDir)
                            .sorted((a, b) -> b.compareTo(a))
                            .forEach(path -> {
                                try { Files.deleteIfExists(path); } catch (IOException ignored) {}
                            });
                } catch (IOException ignored) {}
            }
        }
    }
}