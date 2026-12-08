package project.backend.enums;


public enum SubjectGroup {
    TOAN("Toán"),
    NGU_VAN("Ngữ văn"),
    HOA_HOC("Hoá học"),
    VAT_LY("Vật lý"),
    NGOAI_NGU("Ngoại ngữ"),
    LICH_SU("Lịch sử"),
    DIA_LI("Địa lí"),
    CNTT("Tin học"),
    SINH_HOC("Sinh học");

    private final String label;
    SubjectGroup(String label) { this.label = label; }
    public String getLabel() { return label; }
}
