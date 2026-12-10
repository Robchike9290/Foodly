package org.foodly;

import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.io.IOException;

@RestController
public class RootController {

    @GetMapping("/api/prototype")
    public ResponseEntity<Resource> prototype() throws IOException {
        Resource file = new ClassPathResource("static/UI Prototype.fig");
        if (!file.exists()) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"UI Prototype.fig\"")
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(file);
    }
}