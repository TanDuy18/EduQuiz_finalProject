package project.backend.dto;

public record QuizSummaryDto(
        Long id,
        String title,
        String subject,
        String level,
        int questionCount,
        int durationMinutes,
        double rating,
        int ratingCount,
        int plays,
        boolean popular,
        String visibility, // PRIVATE / PUBLIC / ASSIGNED
        String status) {

}
