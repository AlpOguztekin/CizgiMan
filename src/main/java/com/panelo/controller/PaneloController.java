package com.panelo.controller;

import com.panelo.service.PaneloService;
import jakarta.servlet.http.HttpSession;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.*;

@Controller
public class PaneloController {
    private final PaneloService service;

    public PaneloController(PaneloService service) {
        this.service = service;
    }

    @GetMapping("/")
    public String home(Model model) {
        model.addAttribute("series", service.catalog(null));
        return "home";
    }

    @GetMapping("/series")
    public String series(@RequestParam(required=false) String q,
                         @RequestParam(required=false, defaultValue="title") String sort,
                         Model model) {
        model.addAttribute("series", service.catalog(q, sort));
        model.addAttribute("query", q);
        model.addAttribute("sort", sort);
        return "series";
    }

    @GetMapping("/series/{id}")
    public String detail(@PathVariable int id, Model model) {
        model.addAttribute("series", service.seriesDetail(id));
        model.addAttribute("chapters", service.chapters(id));
        return "detail";
    }

    @GetMapping("/library")
    public String library(HttpSession session, Model model) {
        Object userId = session.getAttribute("userId");
        if (userId == null) return "redirect:/login";
        model.addAttribute("entries", service.library((Integer) userId));
        model.addAttribute("catalog", service.catalog(null));
        return "library";
    }

    @PostMapping("/library")
    public String saveLibrary(HttpSession session,
                              @RequestParam int seriesId,
                              @RequestParam String status,
                              @RequestParam(defaultValue="false") boolean favorite) {
        Object userId = session.getAttribute("userId");
        if (userId == null) return "redirect:/login";
        service.saveLibrary((Integer) userId, seriesId, status, favorite);
        return "redirect:/library";
    }

    @PostMapping("/reviews")
    public String saveReview(HttpSession session,
                             @RequestParam int seriesId,
                             @RequestParam int rating,
                             @RequestParam(required=false) String comment) {
        Object userId = session.getAttribute("userId");
        if (userId == null) return "redirect:/login";
        service.saveReview((Integer) userId, seriesId, rating, comment == null ? "" : comment);
        return "redirect:/series/" + seriesId;
    }

    @PostMapping("/logs")
    public String saveLog(HttpSession session,
                          @RequestParam int seriesId,
                          @RequestParam(required=false) Integer chapterId,
                          @RequestParam String logType,
                          @RequestParam(required=false) String note) {
        Object userId = session.getAttribute("userId");
        if (userId == null) return "redirect:/login";
        service.saveReadingLog((Integer) userId, seriesId, chapterId, logType, note);
        return "redirect:/series/" + seriesId;
    }

    @GetMapping("/analytics")
    public String analytics(Model model) {
        model.addAttribute("analytics", service.analytics());
        model.addAttribute("ranked", service.fiveAnalytics());
        return "analytics";
    }

    @GetMapping("/admin")
    public String admin(HttpSession session, Model model) {
        Object role = session.getAttribute("role");
        if (!"admin".equals(role) && !"editor".equals(role)) return "redirect:/login";
        model.addAttribute("series", service.catalog(null));
        model.addAttribute("schools", service.schools());
        model.addAttribute("publishers", service.publishers());
        model.addAttribute("users", service.users());
        model.addAttribute("moderationReviews", service.reviewsForModeration());
        return "admin";
    }

    @PostMapping("/admin/series")
    public String createSeries(HttpSession session,
            @RequestParam String title, @RequestParam(required=false) String originalTitle,
            @RequestParam(required=false) String description, @RequestParam int schoolId,
            @RequestParam(required=false) Integer publisherId, @RequestParam String status,
            @RequestParam(required=false) Integer startYear, @RequestParam(required=false) Integer endYear,
            @RequestParam String readingDirection, @RequestParam String ageRating,
            @RequestParam(required=false) String coverPath, @RequestParam(required=false) Integer chapterCount,
            @RequestParam(required=false) Integer volumeCount) {
        Object role = session.getAttribute("role");
        if (!"admin".equals(role) && !"editor".equals(role)) return "redirect:/login";
        service.createSeries(title, originalTitle, description, schoolId, publisherId, status, startYear, endYear,
                readingDirection, ageRating, coverPath, chapterCount, volumeCount);
        return "redirect:/admin";
    }

    @PostMapping("/admin/series/{id}/update")
    public String updateSeries(HttpSession session, @PathVariable int id,
            @RequestParam String title, @RequestParam(required=false) String originalTitle,
            @RequestParam(required=false) String description, @RequestParam int schoolId,
            @RequestParam(required=false) Integer publisherId, @RequestParam String status,
            @RequestParam(required=false) Integer startYear, @RequestParam(required=false) Integer endYear,
            @RequestParam String readingDirection, @RequestParam String ageRating,
            @RequestParam(required=false) String coverPath, @RequestParam(required=false) Integer chapterCount,
            @RequestParam(required=false) Integer volumeCount) {
        Object role = session.getAttribute("role");
        if (!"admin".equals(role) && !"editor".equals(role)) return "redirect:/login";
        service.updateSeries(id, title, originalTitle, description, schoolId, publisherId, status, startYear, endYear,
                readingDirection, ageRating, coverPath, chapterCount, volumeCount);
        return "redirect:/admin";
    }

    @PostMapping("/admin/series/{id}/delete")
    public String deleteSeries(HttpSession session, @PathVariable int id) {
        if (!"admin".equals(session.getAttribute("role"))) return "redirect:/login";
        service.deleteSeries(id);
        return "redirect:/admin";
    }

    @PostMapping("/admin/chapters")
    public String createChapter(HttpSession session, @RequestParam int seriesId,
            @RequestParam(required=false) Integer volumeId, @RequestParam double chapterNumber,
            @RequestParam(defaultValue="TR") String languageCode, @RequestParam(required=false) String title,
            @RequestParam(required=false) Integer pageCount) {
        Object role = session.getAttribute("role");
        if (!"admin".equals(role) && !"editor".equals(role)) return "redirect:/login";
        service.createChapter(seriesId, volumeId, chapterNumber, languageCode, title, pageCount);
        return "redirect:/admin";
    }

    @PostMapping("/admin/users/{id}/role")
    public String setUserRole(HttpSession session, @PathVariable int id, @RequestParam int roleId) {
        if (!"admin".equals(session.getAttribute("role"))) return "redirect:/login";
        service.setUserRole(id, roleId);
        return "redirect:/admin";
    }

    @PostMapping("/admin/users/{id}/active")
    public String setUserActive(HttpSession session, @PathVariable int id,
                                @RequestParam(defaultValue="false") boolean active) {
        if (!"admin".equals(session.getAttribute("role"))) return "redirect:/login";
        service.setUserActive(id, active);
        return "redirect:/admin";
    }

    @PostMapping("/admin/reviews/{id}/delete")
    public String deleteReview(HttpSession session, @PathVariable int id) {
        if (!"admin".equals(session.getAttribute("role"))) return "redirect:/login";
        service.deleteReview(id);
        return "redirect:/admin";
    }

    @GetMapping("/admin/series/{id}/edit")
    public String editSeries(HttpSession session, @PathVariable int id, Model model) {
        Object role = session.getAttribute("role");
        if (!"admin".equals(role) && !"editor".equals(role)) return "redirect:/login";
        model.addAttribute("series", service.seriesDetail(id));
        model.addAttribute("schools", service.schools());
        model.addAttribute("publishers", service.publishers());
        return "series-edit";
    }

    @PostMapping("/admin/publishers")
    public String createPublisher(HttpSession session,@RequestParam String name,@RequestParam(required=false) Integer countryId,@RequestParam(required=false) Integer foundedYear,@RequestParam(required=false) String website) {
        if (!"admin".equals(session.getAttribute("role")) && !"editor".equals(session.getAttribute("role"))) return "redirect:/login";
        service.createPublisher(name,countryId,foundedYear,website); return "redirect:/admin";
    }

    @PostMapping("/admin/creators")
    public String createCreator(HttpSession session,@RequestParam String fullName,@RequestParam(required=false) Integer countryId,@RequestParam(required=false) String bio) {
        if (!"admin".equals(session.getAttribute("role")) && !"editor".equals(session.getAttribute("role"))) return "redirect:/login";
        service.createCreator(fullName,countryId,bio); return "redirect:/admin";
    }

    @PostMapping("/admin/genres")
    public String createGenre(HttpSession session,@RequestParam String name) {
        if (!"admin".equals(session.getAttribute("role")) && !"editor".equals(session.getAttribute("role"))) return "redirect:/login";
        service.createGenre(name); return "redirect:/admin";
    }

    @PostMapping("/admin/schools")
    public String createSchool(HttpSession session,@RequestParam String name,@RequestParam String direction) {
        if (!"admin".equals(session.getAttribute("role")) && !"editor".equals(session.getAttribute("role"))) return "redirect:/login";
        service.createComicSchool(name,direction); return "redirect:/admin";
    }
}
