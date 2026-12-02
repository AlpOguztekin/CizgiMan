package com.panelo;

import com.panelo.config.PasswordConfig;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.crypto.password.PasswordEncoder;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest
class PaneloApplicationTests {
    private final PasswordEncoder encoder = new PasswordConfig().passwordEncoder();

    @Test
    void contextLoads() {
    }

    @Test
    void passwordEncoderVerifiesOnlyMatchingPassword() {
        String hash = encoder.encode("panelo123");
        assertTrue(encoder.matches("panelo123", hash));
        assertFalse(encoder.matches("wrong-password", hash));
    }
}
