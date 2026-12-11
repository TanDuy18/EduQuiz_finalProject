package project.backend.enums;

public enum AttemptStatus{
    IN_PROGRESS,
    SUBMITTED,    // have done
    EXPIRED,      // End time
    ABANDONED // User tự bỏ -> ko tính count
}
