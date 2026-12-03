package com.panelo;

import com.panelo.service.PaneloService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class PaneloServiceTest {
    private JdbcTemplate jdbc;
    private PaneloService service;

    @BeforeEach
    void setUp() {
        jdbc = mock(JdbcTemplate.class);
        service = new PaneloService(jdbc, mock(PasswordEncoder.class));
        when(jdbc.queryForList(anyString(), any(Object[].class))).thenReturn(List.of());
    }

    @Test
    void catalogBindsEveryFilterAndUsesOnlyWhitelistedSorts() {
        service.catalog("moon", "title; DROP TABLE users", 2, 5, "ongoing", 7, 2024, "teen");

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        ArgumentCaptor<Object[]> parameters = ArgumentCaptor.forClass(Object[].class);
        verify(jdbc).queryForList(sql.capture(), parameters.capture());

        assertTrue(sql.getValue().contains("school_id=?"));
        assertTrue(sql.getValue().contains("sg.genre_id=?"));
        assertTrue(sql.getValue().contains("status=?"));
        assertTrue(sql.getValue().contains("publisher_id=?"));
        assertTrue(sql.getValue().contains("age_rating=?"));
        assertTrue(sql.getValue().endsWith("ORDER BY title ASC"));
        assertEquals(List.of("moon", "moon", 2, 5, "ongoing", 7, 2024, 2024, "teen"),
                Arrays.asList(parameters.getValue()));
    }

    @Test
    void adminCatalogPageUsesBoundedParameterizedQuery() {
        service.catalogPage(26, 50);

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        ArgumentCaptor<Object[]> parameters = ArgumentCaptor.forClass(Object[].class);
        verify(jdbc).queryForList(sql.capture(), parameters.capture());

        assertTrue(sql.getValue().contains("LIMIT ? OFFSET ?"));
        assertEquals(List.of(26, 50), Arrays.asList(parameters.getValue()));
    }

    @Test
    void seriesOptionsSearchIsBoundedAndTrimsQuery() {
        service.seriesOptions("  moon  ");

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        ArgumentCaptor<Object[]> parameters = ArgumentCaptor.forClass(Object[].class);
        verify(jdbc).queryForList(sql.capture(), parameters.capture());

        assertTrue(sql.getValue().contains("LIMIT 30"));
        assertEquals(List.of("moon"), Arrays.asList(parameters.getValue()));
    }

    @Test
    void adminUserAndReviewPagesUseDatabaseLimits() {
        service.usersPage(26, 25);
        service.reviewsForModerationPage(26, 50);

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        ArgumentCaptor<Object[]> parameters = ArgumentCaptor.forClass(Object[].class);
        verify(jdbc, org.mockito.Mockito.times(2)).queryForList(sql.capture(), parameters.capture());

        assertTrue(sql.getAllValues().get(0).contains("LIMIT ? OFFSET ?"));
        assertTrue(sql.getAllValues().get(1).contains("LIMIT ? OFFSET ?"));
        assertEquals(List.of(26, 25), Arrays.asList(parameters.getAllValues().get(0)));
        assertEquals(List.of(26, 50), Arrays.asList(parameters.getAllValues().get(1)));
    }

    @Test
    void adminPageRejectsInvalidLimits() {
        assertThrows(IllegalArgumentException.class, () -> service.catalogPage(101, 0));
        assertThrows(IllegalArgumentException.class, () -> service.usersPage(26, -1));
    }
}
