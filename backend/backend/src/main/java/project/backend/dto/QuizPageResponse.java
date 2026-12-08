package project.backend.dto;

import java.util.List;

public record QuizPageResponse(
    List<QuizSummaryDto> content,
    int page,
    int size,
    long totalElements,
    int totalPages
) {}
