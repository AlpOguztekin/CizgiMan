package com.panelo.controller;

import com.panelo.service.PaneloService;
import jakarta.servlet.http.HttpSession;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;

import java.util.Map;

@Controller
public class AuthController {
    private final PaneloService service;

    public AuthController(PaneloService service) {
        this.service = service;
    }

    @GetMapping("/login")
    public String loginPage() {
        return "login";
    }

    @PostMapping("/login")
    public String login(@RequestParam String username,
                        @RequestParam String password,
                        HttpSession session,
                        Model model) {
        Map<String,Object> user = service.authenticate(username, password);
        if (user == null) {
            model.addAttribute("error", "Kullanıcı adı veya şifre hatalı.");
            return "login";
        }
        session.setAttribute("userId", user.get("user_id"));
        session.setAttribute("username", user.get("username"));
        session.setAttribute("role", user.get("role_name"));
        return "redirect:/";
    }

    @PostMapping("/logout")
    public String logout(HttpSession session) {
        session.invalidate();
        return "redirect:/";
    }

    @PostMapping("/register")
    public String register(@RequestParam String username,
                           @RequestParam String email,
                           @RequestParam String password,
                           HttpSession session,
                           Model model) {
        try {
            int userId = service.register(username, email, password);
            session.setAttribute("userId", userId);
            session.setAttribute("username", username);
            session.setAttribute("role", "reader");
            return "redirect:/";
        } catch (Exception exception) {
            model.addAttribute("error", "Bu kullanıcı adı veya e-posta zaten kullanılıyor.");
            return "login";
        }
    }
}
