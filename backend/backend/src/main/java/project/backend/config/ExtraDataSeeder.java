package project.backend.config;

import java.util.HashSet;
import java.util.List;
import java.util.Set;

import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import lombok.extern.slf4j.Slf4j;
import project.backend.entity.EducationLevel;
import project.backend.entity.Question;
import project.backend.entity.QuestionOption;
import project.backend.entity.Quiz;
import project.backend.entity.Subject;
import project.backend.entity.User;
import project.backend.enums.Difficulty;
import project.backend.enums.QuestionType;
import project.backend.enums.QuizStatus;
import project.backend.enums.QuizVisibility;

/**
 * Nạp thêm 20 đề mẫu (200 câu hỏi): 7 đề THCS, 8 đề THPT, 5 đề Đại học.
 *
 * Bật bằng application.properties:  app.seed.enabled=true
 * Chạy sau DataSeeder (nhớ gắn @Order(1) cho DataSeeder).
 * Kiểm tra theo tên đề nên chạy lại nhiều lần không bị nhân đôi,
 * và chạy được cả khi database đã có dữ liệu từ trước.
 */
@Slf4j
@Component
@Order(2)
@ConditionalOnProperty(name = "app.seed.enabled", havingValue = "true")
public class ExtraDataSeeder implements CommandLineRunner {

    @PersistenceContext
    private EntityManager em;

    // ---------------------------------------------------------------- khung

    private record Q(String content, QuestionType type, String explanation,
                     List<String> options, Set<Integer> correct) {}

    /** Một đáp án đúng, 4 lựa chọn. correct = 'A'..'D'. */
    private static Q s(String content, char correct, String explanation,
                       String a, String b, String c, String d) {
        return new Q(content, QuestionType.SINGLE_CHOICE, explanation,
                List.of(a, b, c, d), Set.of(correct - 'A'));
    }

    /** Nhiều đáp án đúng. correct = chuỗi chữ cái, ví dụ "AC". */
    private static Q m(String content, String correct, String explanation,
                       String a, String b, String c, String d) {
        Set<Integer> idx = new HashSet<>();
        for (char ch : correct.toCharArray()) {
            idx.add(ch - 'A');
        }
        return new Q(content, QuestionType.MULTIPLE_CHOICE, explanation,
                List.of(a, b, c, d), idx);
    }

    /** Đúng / Sai. */
    private static Q tf(String content, boolean answer, String explanation) {
        return new Q(content, QuestionType.TRUE_FALSE, explanation,
                List.of("Đúng", "Sai"), Set.of(answer ? 0 : 1));
    }

    // ----------------------------------------------------------------- chạy

    @Override
    @Transactional
    public void run(String... args) {
        User owner = em.createQuery("select u from User u where u.username = :n", User.class)
                .setParameter("n", "giangvien")
                .getResultStream().findFirst().orElse(null);
        EducationLevel thcs = findLevel("THCS");
        EducationLevel thpt = findLevel("THPT");
        EducationLevel dh = findLevel("UNIVERSITY");

        if (owner == null || thcs == null || thpt == null || dh == null) {
            log.warn("ExtraDataSeeder: chưa có tài khoản giangvien hoặc cấp học, bỏ qua. "
                    + "Hãy chắc chắn DataSeeder chạy trước (@Order(1)).");
            return;
        }

        long before = countQuizzes();
        seedThcs(owner, thcs);
        seedThpt(owner, thpt);
        seedUniversity(owner, dh);
        long added = countQuizzes() - before;

        log.info("ExtraDataSeeder: đã thêm {} đề mới.", added);
    }

    // ============================== THCS ==============================

    private void seedThcs(User owner, EducationLevel thcs) {
        Subject nguVan9 = subject("Ngữ văn 9", "Ngữ văn lớp 9", thcs);
        Subject suu9 = subject("Lịch sử 9", "Lịch sử lớp 9", thcs);
        Subject hoa9 = subject("Hóa học 9", "Hóa học lớp 9", thcs);
        Subject sinh9 = subject("Sinh học 9", "Sinh học lớp 9", thcs);
        Subject toan9 = subject("Toán 9", "Toán lớp 9", thcs);
        Subject anh9 = subject("Tiếng Anh 9", "Tiếng Anh lớp 9", thcs);
        Subject ly9 = subject("Vật lí 9", "Vật lí lớp 9", thcs);

        addQuiz(nguVan9, owner, "Ngữ văn 9: Truyện Kiều và văn học trung đại",
                "Tác giả, thể thơ, nguồn gốc và nghệ thuật của Truyện Kiều.",
                s("Tác giả của Truyện Kiều là:", 'A',
                        "Truyện Kiều là kiệt tác của đại thi hào Nguyễn Du.",
                        "Nguyễn Du", "Nguyễn Trãi", "Nguyễn Đình Chiểu", "Hồ Xuân Hương"),
                s("Truyện Kiều được viết bằng thể thơ:", 'B',
                        "Truyện Kiều viết bằng thể thơ lục bát (câu 6 chữ xen câu 8 chữ).",
                        "song thất lục bát", "lục bát", "thất ngôn bát cú", "ngũ ngôn"),
                s("Cốt truyện của Truyện Kiều dựa theo tác phẩm của Trung Quốc là:", 'C',
                        "Nguyễn Du lấy cốt truyện từ Kim Vân Kiều truyện của Thanh Tâm Tài Nhân rồi sáng tạo thêm.",
                        "Tam quốc diễn nghĩa", "Tây du kí", "Kim Vân Kiều truyện", "Thủy hử"),
                s("Em gái của Thúy Kiều trong truyện là:", 'D',
                        "Thúy Vân là em gái của Thúy Kiều.",
                        "Thúy Liễu", "Thúy Lan", "Thúy Hoa", "Thúy Vân"),
                s("Tên tự của Nguyễn Du là:", 'A',
                        "Nguyễn Du tự là Tố Như, hiệu là Thanh Hiên.",
                        "Tố Như", "Tố Hữu", "Tản Đà", "Tú Xương"),
                s("Năm 1965, Nguyễn Du được UNESCO tôn vinh là:", 'B',
                        "UNESCO ghi nhận Nguyễn Du là Danh nhân văn hóa thế giới nhân kỉ niệm 200 năm ngày sinh.",
                        "nhà thơ lớn nhất Đông Nam Á", "danh nhân văn hóa thế giới",
                        "nhà văn đoạt giải Nôben", "nhà thơ cổ điển châu Á"),
                tf("Truyện Kiều gồm 3254 câu thơ lục bát.", true,
                        "Tác phẩm có tất cả 3254 câu thơ lục bát."),
                s("Đoạn trích 'Chị em Thúy Kiều' chủ yếu miêu tả:", 'C',
                        "Đoạn trích giới thiệu vẻ đẹp và tài năng của hai chị em Thúy Kiều và Thúy Vân.",
                        "cuộc đời lưu lạc của Thúy Kiều", "cảnh Kiều gặp Kim Trọng",
                        "vẻ đẹp và tài năng của hai chị em Thúy Kiều, Thúy Vân",
                        "cảnh Kiều báo ân báo oán"),
                s("Bút pháp 'tả cảnh ngụ tình' là:", 'A',
                        "Cảnh vật được miêu tả để gián tiếp bộc lộ tâm trạng của nhân vật.",
                        "miêu tả cảnh vật để gián tiếp bộc lộ tâm trạng nhân vật",
                        "kể lại sự việc theo trình tự thời gian",
                        "liệt kê nhiều cảnh vật liên tiếp", "dùng điển cố để chỉ cảnh vật"),
                m("Chọn các tác phẩm của Nguyễn Du:", "BD",
                        "Văn tế thập loại chúng sinh và Bắc hành tạp lục là của Nguyễn Du; Lục Vân Tiên của Nguyễn Đình Chiểu, Chinh phụ ngâm của Đặng Trần Côn.",
                        "Lục Vân Tiên", "Văn tế thập loại chúng sinh",
                        "Chinh phụ ngâm", "Bắc hành tạp lục"));

        addQuiz(suu9, owner, "Lịch sử 9: Việt Nam giai đoạn 1919–1945",
                "Nguyễn Ái Quốc, thành lập Đảng, Xô viết Nghệ - Tĩnh và Cách mạng tháng Tám.",
                s("Đảng Cộng sản Việt Nam được thành lập vào ngày:", 'A',
                        "Hội nghị hợp nhất các tổ chức cộng sản kết thúc ngày 3/2/1930, ngày này được lấy làm ngày thành lập Đảng.",
                        "3/2/1930", "2/9/1945", "19/5/1890", "7/5/1954"),
                s("Nguyễn Ái Quốc ra đi tìm đường cứu nước vào năm:", 'B',
                        "Ngày 5/6/1911, Nguyễn Tất Thành rời bến Nhà Rồng ra đi tìm đường cứu nước.",
                        "1905", "1911", "1920", "1930"),
                s("Phong trào Xô viết Nghệ - Tĩnh diễn ra trong những năm:", 'C',
                        "Phong trào cách mạng 1930–1931 đỉnh cao là Xô viết Nghệ - Tĩnh.",
                        "1925–1926", "1928–1929", "1930–1931", "1936–1939"),
                s("Mặt trận Việt Minh được thành lập năm 1941 tại:", 'B',
                        "Hội nghị Trung ương 8 họp tại Pác Bó (Cao Bằng) đã thành lập Mặt trận Việt Minh.",
                        "Tân Trào", "Pác Bó (Cao Bằng)", "Hà Nội", "Đình Bảng"),
                s("Nhật đảo chính Pháp ở Đông Dương vào ngày:", 'C',
                        "Đêm 9/3/1945, Nhật làm cuộc đảo chính lật đổ Pháp ở Đông Dương.",
                        "9/3/1940", "22/9/1940", "9/3/1945", "19/8/1945"),
                s("Ngày 2/9/1945, Chủ tịch Hồ Chí Minh đọc Tuyên ngôn Độc lập tại:", 'A',
                        "Buổi lễ diễn ra tại Quảng trường Ba Đình, Hà Nội.",
                        "Quảng trường Ba Đình, Hà Nội", "Tân Trào, Tuyên Quang",
                        "Nhà hát Lớn, Hà Nội", "Dinh Độc Lập, Sài Gòn"),
                tf("Nước Việt Nam Dân chủ Cộng hòa ra đời sau thắng lợi của Cách mạng tháng Tám năm 1945.", true,
                        "Cách mạng tháng Tám thành công dẫn tới sự ra đời của nước Việt Nam Dân chủ Cộng hòa."),
                s("Hội nghị hợp nhất các tổ chức cộng sản đầu năm 1930 họp tại:", 'B',
                        "Hội nghị diễn ra ở Hương Cảng (Hồng Kông, Trung Quốc) dưới sự chủ trì của Nguyễn Ái Quốc.",
                        "Hà Nội", "Hương Cảng (Trung Quốc)", "Matxcơva (Liên Xô)", "Quảng Châu (Trung Quốc)"),
                s("Tổng Bí thư đầu tiên của Đảng (tháng 10/1930) là:", 'D',
                        "Tại Hội nghị Trung ương tháng 10/1930, Trần Phú được bầu làm Tổng Bí thư đầu tiên.",
                        "Lê Duẩn", "Trường Chinh", "Hà Huy Tập", "Trần Phú"),
                m("Chọn các sự kiện diễn ra trong năm 1945:", "ABD",
                        "Việc thành lập Đảng diễn ra năm 1930, ba sự kiện còn lại đều diễn ra năm 1945.",
                        "Nhật đảo chính Pháp ở Đông Dương",
                        "Tổng khởi nghĩa tháng Tám thắng lợi",
                        "Đảng Cộng sản Việt Nam được thành lập",
                        "Chủ tịch Hồ Chí Minh đọc Tuyên ngôn Độc lập"));

        addQuiz(hoa9, owner, "Hóa học 9: Kim loại và phi kim",
                "Tính chất của kim loại, phi kim, dãy hoạt động hóa học và hợp kim.",
                s("Kim loại nào sau đây tác dụng với nước ở nhiệt độ thường?", 'A',
                        "Natri là kim loại kiềm, phản ứng mạnh với nước tạo NaOH và khí H₂.",
                        "Na", "Cu", "Fe", "Ag"),
                s("Khí clo (Cl₂) ở điều kiện thường có màu:", 'B',
                        "Clo là chất khí màu vàng lục, mùi hắc và độc.",
                        "không màu", "vàng lục", "nâu đỏ", "tím"),
                s("Dãy kim loại nào được sắp xếp theo chiều hoạt động hóa học giảm dần?", 'A',
                        "Thứ tự trong dãy hoạt động: K, Mg, Fe, Cu (mạnh đến yếu).",
                        "K, Mg, Fe, Cu", "Cu, Fe, Mg, K", "Fe, K, Cu, Mg", "Mg, K, Fe, Cu"),
                s("Cho sắt tác dụng với dung dịch HCl, khí thoát ra là:", 'C',
                        "Fe + 2HCl → FeCl₂ + H₂.",
                        "oxi", "clo", "hiđro", "cacbon đioxit"),
                s("Tính chất nào sau đây KHÔNG phải tính chất vật lí chung của kim loại?", 'D',
                        "Kim loại có tính dẻo, dẫn điện, dẫn nhiệt và có ánh kim; kim loại không giòn.",
                        "tính dẻo", "dẫn điện", "ánh kim", "giòn"),
                s("Hợp kim của sắt với cacbon (hàm lượng C dưới 2%) gọi là:", 'B',
                        "Thép có hàm lượng cacbon dưới 2%, gang có từ 2% đến 5%.",
                        "gang", "thép", "đồng thau", "inox"),
                tf("Phần lớn phi kim không dẫn điện.", true,
                        "Hầu hết phi kim không dẫn điện, trừ than chì."),
                s("Khí nào sau đây là nguyên nhân chính gây hiệu ứng nhà kính?", 'C',
                        "CO₂ hấp thụ bức xạ nhiệt, là khí nhà kính chủ yếu.",
                        "O₂", "N₂", "CO₂", "H₂"),
                s("Để bảo quản kim loại natri, người ta ngâm nó trong:", 'B',
                        "Natri phản ứng với nước và oxi nên được ngâm trong dầu hỏa.",
                        "nước", "dầu hỏa", "giấm ăn", "cồn"),
                m("Chọn các nguyên tố phi kim:", "ABD",
                        "Clo, lưu huỳnh và cacbon là phi kim; natri là kim loại.",
                        "Clo", "Lưu huỳnh", "Natri", "Cacbon"));

        addQuiz(sinh9, owner, "Sinh học 9: Di truyền và biến dị",
                "Quy luật Menđen, nhiễm sắc thể, đột biến và di truyền ở người.",
                s("Người được coi là cha đẻ của di truyền học là:", 'B',
                        "Gregor Menđen đặt nền móng cho di truyền học qua các thí nghiệm trên đậu Hà Lan.",
                        "Đacuyn", "Menđen", "Lamac", "Moocgan"),
                s("Menđen tiến hành thí nghiệm lai trên đối tượng chủ yếu là:", 'C',
                        "Đậu Hà Lan có nhiều cặp tính trạng tương phản, dễ trồng và tự thụ phấn nghiêm ngặt.",
                        "ruồi giấm", "bắp ngô", "đậu Hà Lan", "cà chua"),
                s("Phép lai phân tích dùng để:", 'A',
                        "Lai cá thể mang tính trạng trội với cá thể mang tính trạng lặn để xác định kiểu gen.",
                        "xác định kiểu gen của cơ thể mang tính trạng trội",
                        "tạo ra giống thuần chủng", "gây đột biến gen", "tăng năng suất cây trồng"),
                s("F₁ đồng tính, F₂ phân li kiểu hình theo tỉ lệ 3 : 1 là nội dung của:", 'B',
                        "Đó là quy luật phân li của Menđen.",
                        "quy luật phân li độc lập", "quy luật phân li",
                        "quy luật liên kết gen", "quy luật hoán vị gen"),
                s("Phép lai AaBb × AaBb (các gen phân li độc lập, trội hoàn toàn) cho tỉ lệ kiểu hình ở đời con:", 'D',
                        "Hai cặp gen phân li độc lập cho tỉ lệ 9 : 3 : 3 : 1.",
                        "3 : 1", "1 : 1 : 1 : 1", "1 : 2 : 1", "9 : 3 : 3 : 1"),
                s("Dạng nào sau đây KHÔNG phải đột biến cấu trúc nhiễm sắc thể?", 'D',
                        "Thể ba (2n + 1) là đột biến số lượng nhiễm sắc thể.",
                        "mất đoạn", "lặp đoạn", "đảo đoạn", "thể ba (2n + 1)"),
                tf("Hội chứng Tơcnơ ở người là do bộ nhiễm sắc thể chỉ có một nhiễm sắc thể giới tính X (OX).", true,
                        "Người bị Tơcnơ có bộ nhiễm sắc thể 2n = 45 với kiểu OX."),
                s("Cặp nhiễm sắc thể giới tính của nam giới là:", 'B',
                        "Nam có cặp XY, nữ có cặp XX.",
                        "XX", "XY", "XO", "YY"),
                s("Gen là một đoạn ADN mang thông tin quy định cấu trúc của:", 'C',
                        "Mỗi gen mã hóa cho một loại prôtêin hoặc một loại ARN.",
                        "tế bào", "lipit", "một loại prôtêin hoặc một loại ARN", "đường glucôzơ"),
                m("Chọn các bệnh và tật di truyền ở người:", "AB",
                        "Bạch tạng và mù màu là bệnh di truyền; cảm cúm và sốt rét do tác nhân gây bệnh bên ngoài.",
                        "Bệnh bạch tạng", "Bệnh mù màu", "Cảm cúm", "Sốt rét"));

        addQuiz(toan9, owner, "Toán 9: Đường tròn và hình học không gian",
                "Chu vi, diện tích, tứ giác nội tiếp, hình trụ, hình nón và hình cầu.",
                s("Diện tích hình tròn bán kính R được tính bằng công thức:", 'B',
                        "S = πR².",
                        "2πR", "πR²", "πR", "2πR²"),
                s("Chu vi đường tròn bán kính R là:", 'A',
                        "C = 2πR.",
                        "2πR", "πR²", "πR", "4πR"),
                s("Góc ở tâm có số đo 80° thì cung bị chắn có số đo:", 'B',
                        "Số đo cung bằng số đo góc ở tâm chắn cung đó.",
                        "40°", "80°", "160°", "280°"),
                s("Thể tích hình trụ có bán kính đáy r và chiều cao h là:", 'C',
                        "V = πr²h.",
                        "2πrh", "πr²", "πr²h", "(1/3)πr²h"),
                s("Diện tích xung quanh của hình nón có bán kính đáy r và đường sinh l là:", 'D',
                        "Sxq = πrl.",
                        "2πrl", "πr²l", "πrh", "πrl"),
                s("Thể tích hình cầu bán kính R là:", 'B',
                        "V = (4/3)πR³.",
                        "4πR²", "(4/3)πR³", "(1/3)πR³", "πR³"),
                tf("Tiếp tuyến của đường tròn vuông góc với bán kính đi qua tiếp điểm.", true,
                        "Đây là tính chất cơ bản của tiếp tuyến."),
                s("Trong tứ giác nội tiếp, tổng số đo hai góc đối diện bằng:", 'C',
                        "Hai góc đối của tứ giác nội tiếp bù nhau, tổng là 180°.",
                        "90°", "120°", "180°", "360°"),
                s("Hình nón có bán kính đáy 3 cm và chiều cao 4 cm thì đường sinh dài:", 'B',
                        "l = √(3² + 4²) = 5 cm.",
                        "4 cm", "5 cm", "7 cm", "25 cm"),
                m("Chọn các tứ giác luôn nội tiếp được đường tròn:", "ABD",
                        "Hình chữ nhật, hình vuông và hình thang cân đều nội tiếp được; hình bình hành nói chung thì không.",
                        "hình chữ nhật", "hình vuông", "hình bình hành", "hình thang cân"));

        addQuiz(anh9, owner, "Tiếng Anh 9: Từ vựng và cụm động từ",
                "Cụm động từ, kết hợp từ, từ đồng nghĩa và trái nghĩa thường gặp.",
                s("The phrasal verb 'look after' means:", 'B',
                        "Look after nghĩa là chăm sóc (take care of).",
                        "search for", "take care of", "wait for", "admire"),
                s("The phrasal verb 'give up' means:", 'C',
                        "Give up nghĩa là từ bỏ, ngừng làm việc gì đó.",
                        "start", "continue", "stop doing something", "increase"),
                s("She felt very ____ before the exam.", 'A',
                        "Sau 'felt' cần một tính từ: anxious (lo lắng).",
                        "anxious", "anxiety", "anxiously", "anxieties"),
                s("Choose the word closest in meaning to 'huge':", 'B',
                        "Huge và enormous đều có nghĩa là rất lớn.",
                        "tiny", "enormous", "narrow", "weak"),
                s("Choose the word OPPOSITE in meaning to 'generous':", 'C',
                        "Generous là hào phóng, trái nghĩa là selfish (ích kỉ).",
                        "kind", "friendly", "selfish", "helpful"),
                s("The ____ of living in big cities is getting higher.", 'D',
                        "Cụm cố định là 'the cost of living' (chi phí sinh hoạt).",
                        "price", "value", "charge", "cost"),
                tf("'Make a decision' is a correct collocation in English.", true,
                        "Người Anh dùng make a decision, không dùng do a decision."),
                s("He is very interested ____ learning English.", 'B',
                        "Cấu trúc: be interested in + V-ing.",
                        "on", "in", "at", "for"),
                s("We should reduce, reuse and ____ to protect the environment.", 'A',
                        "Ba chữ R quen thuộc là reduce, reuse và recycle.",
                        "recycle", "remove", "replace", "repeat"),
                m("Select all the phrasal verbs:", "AC",
                        "Turn on và take off là cụm động từ; beautiful và happiness không phải.",
                        "turn on", "beautiful", "take off", "happiness"));

        addQuiz(ly9, owner, "Vật lí 9: Điện từ học và năng lượng",
                "Từ trường, cảm ứng điện từ, máy biến thế và bảo toàn năng lượng.",
                s("Xung quanh một nam châm có:", 'B',
                        "Nam châm tạo ra từ trường trong không gian xung quanh nó.",
                        "điện trường", "từ trường", "trọng trường", "không có trường nào"),
                s("Quy tắc nắm tay phải dùng để xác định:", 'A',
                        "Quy tắc nắm tay phải xác định chiều đường sức từ trong lòng ống dây có dòng điện.",
                        "chiều đường sức từ trong lòng ống dây có dòng điện",
                        "chiều của lực điện từ", "chiều của dòng điện cảm ứng", "chiều của lực hấp dẫn"),
                s("Quy tắc bàn tay trái dùng để xác định:", 'C',
                        "Quy tắc bàn tay trái xác định chiều lực điện từ tác dụng lên dây dẫn có dòng điện đặt trong từ trường.",
                        "chiều đường sức từ", "chiều dòng điện",
                        "chiều của lực điện từ", "độ lớn của điện trở"),
                s("Dòng điện cảm ứng xuất hiện trong cuộn dây dẫn kín khi:", 'B',
                        "Điều kiện là số đường sức từ xuyên qua tiết diện cuộn dây biến thiên.",
                        "có nam châm đặt cạnh cuộn dây",
                        "số đường sức từ xuyên qua tiết diện cuộn dây biến thiên",
                        "cuộn dây được nối với bóng đèn", "cuộn dây đứng yên trong từ trường đều"),
                s("Máy biến thế dùng để:", 'D',
                        "Máy biến thế làm tăng hoặc giảm hiệu điện thế xoay chiều.",
                        "tạo ra dòng điện một chiều", "tăng công suất của dòng điện",
                        "đổi dòng điện xoay chiều thành một chiều", "biến đổi hiệu điện thế xoay chiều"),
                s("Một máy biến thế có cuộn sơ cấp 1000 vòng, cuộn thứ cấp 500 vòng. Đặt vào cuộn sơ cấp hiệu điện thế 220 V thì ở cuộn thứ cấp là:", 'A',
                        "U₂ = U₁·n₂/n₁ = 220·500/1000 = 110 V.",
                        "110 V", "220 V", "440 V", "500 V"),
                tf("Dòng điện xoay chiều là dòng điện luân phiên đổi chiều.", true,
                        "Chiều của dòng điện xoay chiều thay đổi liên tục theo thời gian."),
                s("Để giảm hao phí điện năng khi truyền tải điện năng đi xa, người ta thường:", 'C',
                        "Tăng hiệu điện thế ở hai đầu đường dây làm giảm cường độ dòng điện, từ đó giảm hao phí.",
                        "giảm tiết diện dây dẫn", "tăng điện trở đường dây",
                        "tăng hiệu điện thế ở hai đầu đường dây", "giảm hiệu điện thế ở hai đầu đường dây"),
                s("Theo định luật bảo toàn năng lượng, năng lượng:", 'B',
                        "Năng lượng không tự sinh ra hoặc mất đi, chỉ chuyển hóa từ dạng này sang dạng khác.",
                        "có thể tự sinh ra", "chỉ chuyển hóa từ dạng này sang dạng khác",
                        "có thể tự mất đi", "luôn tăng theo thời gian"),
                m("Chọn các nguồn năng lượng tái tạo:", "AC",
                        "Năng lượng Mặt Trời và gió là tái tạo; than đá và dầu mỏ là nhiên liệu hóa thạch.",
                        "Năng lượng Mặt Trời", "Than đá", "Năng lượng gió", "Dầu mỏ"));
    }

    // ============================== THPT ==============================

    private void seedThpt(User owner, EducationLevel thpt) {
        Subject nguVan12 = subject("Ngữ văn 12", "Ngữ văn lớp 12", thpt);
        Subject suu12 = subject("Lịch sử 12", "Lịch sử lớp 12", thpt);
        Subject dia12 = subject("Địa lí 12", "Địa lí lớp 12", thpt);
        Subject toan12 = subject("Toán 12", "Toán lớp 12", thpt);
        Subject ly12 = subject("Vật lí 12", "Vật lí lớp 12", thpt);
        Subject hoa12 = subject("Hóa học 12", "Hóa học lớp 12", thpt);
        Subject anh12 = subject("Tiếng Anh 12", "Tiếng Anh lớp 12", thpt);
        Subject sinh12 = subject("Sinh học 12", "Sinh học lớp 12", thpt);

        addQuiz(nguVan12, owner, "Ngữ văn 12: Văn học Việt Nam hiện đại",
                "Tác giả, tác phẩm tiêu biểu của văn học Việt Nam hiện đại.",
                s("Tác giả của truyện ngắn 'Vợ chồng A Phủ' là:", 'B',
                        "Vợ chồng A Phủ nằm trong tập Truyện Tây Bắc của Tô Hoài.",
                        "Kim Lân", "Tô Hoài", "Nguyễn Tuân", "Nam Cao"),
                s("Tác giả của truyện ngắn 'Vợ nhặt' là:", 'C',
                        "Vợ nhặt là truyện ngắn nổi tiếng của Kim Lân.",
                        "Nam Cao", "Tô Hoài", "Kim Lân", "Nguyên Hồng"),
                s("Tác giả của tùy bút 'Người lái đò Sông Đà' là:", 'A',
                        "Người lái đò Sông Đà là của Nguyễn Tuân, in trong tập Sông Đà.",
                        "Nguyễn Tuân", "Hoàng Phủ Ngọc Tường", "Thạch Lam", "Vũ Bằng"),
                s("Bài thơ 'Tây Tiến' là của nhà thơ:", 'D',
                        "Tây Tiến do Quang Dũng sáng tác năm 1948.",
                        "Tố Hữu", "Chế Lan Viên", "Huy Cận", "Quang Dũng"),
                s("Bài thơ 'Việt Bắc' là của nhà thơ:", 'B',
                        "Việt Bắc (1954) là tác phẩm tiêu biểu của Tố Hữu.",
                        "Xuân Diệu", "Tố Hữu", "Nguyễn Đình Thi", "Hoàng Cầm"),
                s("Văn kiện 'Tuyên ngôn Độc lập' (1945) do ai soạn thảo?", 'C',
                        "Chủ tịch Hồ Chí Minh soạn thảo và đọc bản Tuyên ngôn Độc lập.",
                        "Trường Chinh", "Phạm Văn Đồng", "Hồ Chí Minh", "Võ Nguyên Giáp"),
                tf("Bài thơ 'Sóng' là sáng tác của nhà thơ Xuân Quỳnh.", true,
                        "Sóng được Xuân Quỳnh viết năm 1967 trong chuyến đi thực tế ở vùng biển Diêm Điền."),
                s("Đoạn trích 'Đất Nước' (trích trường ca Mặt đường khát vọng) là của nhà thơ:", 'A',
                        "Mặt đường khát vọng là trường ca của Nguyễn Khoa Điềm.",
                        "Nguyễn Khoa Điềm", "Nguyễn Đình Thi", "Chế Lan Viên", "Hữu Thỉnh"),
                s("'Ai đã đặt tên cho dòng sông?' của Hoàng Phủ Ngọc Tường thuộc thể loại:", 'B',
                        "Đây là một bút kí đặc sắc viết về sông Hương.",
                        "truyện ngắn", "bút kí", "thơ tự do", "kịch"),
                m("Chọn các tác phẩm thuộc thể loại truyện ngắn:", "AC",
                        "Vợ nhặt và Vợ chồng A Phủ là truyện ngắn; Tây Tiến và Sóng là thơ.",
                        "Vợ nhặt", "Tây Tiến", "Vợ chồng A Phủ", "Sóng"));

        addQuiz(suu12, owner, "Lịch sử 12: Việt Nam giai đoạn 1954–1975",
                "Hiệp định Giơnevơ, Đồng khởi, Tết Mậu Thân, Hiệp định Pari và đại thắng mùa Xuân 1975.",
                s("Hiệp định Giơnevơ về chấm dứt chiến tranh ở Đông Dương được kí năm:", 'B',
                        "Hiệp định được kí ngày 21/7/1954.",
                        "1945", "1954", "1960", "1973"),
                s("Chiến dịch Điện Biên Phủ kết thúc thắng lợi vào ngày:", 'C',
                        "Chiều 7/5/1954, quân ta đánh chiếm hầm chỉ huy của tướng Đờ Cát.",
                        "19/12/1946", "2/9/1945", "7/5/1954", "30/4/1975"),
                s("Phong trào Đồng khởi ở miền Nam bùng nổ trong những năm:", 'A',
                        "Phong trào Đồng khởi diễn ra trong những năm 1959–1960, mở đầu ở Bến Tre.",
                        "1959–1960", "1965–1966", "1968–1969", "1972–1973"),
                s("Mặt trận Dân tộc giải phóng miền Nam Việt Nam được thành lập ngày:", 'D',
                        "Mặt trận ra đời ngày 20/12/1960.",
                        "3/2/1930", "2/9/1945", "19/5/1941", "20/12/1960"),
                s("Cuộc Tổng tiến công và nổi dậy Tết Mậu Thân diễn ra vào năm:", 'B',
                        "Cuộc tổng tiến công bắt đầu đêm 30 rạng sáng 31/1/1968.",
                        "1965", "1968", "1972", "1975"),
                s("Hiệp định Pari về chấm dứt chiến tranh, lập lại hòa bình ở Việt Nam được kí vào năm:", 'C',
                        "Hiệp định được kí ngày 27/1/1973.",
                        "1954", "1968", "1973", "1975"),
                tf("Chiến dịch Hồ Chí Minh kết thúc thắng lợi vào ngày 30/4/1975, giải phóng hoàn toàn miền Nam.", true,
                        "Ngày 30/4/1975, xe tăng ta húc đổ cổng Dinh Độc Lập, chính quyền Sài Gòn đầu hàng."),
                s("Trận 'Điện Biên Phủ trên không' diễn ra vào thời gian:", 'A',
                        "Trận đánh bại cuộc tập kích bằng máy bay B-52 của Mĩ vào Hà Nội, Hải Phòng diễn ra cuối tháng 12/1972.",
                        "cuối tháng 12/1972", "tháng 1/1968", "tháng 5/1954", "tháng 4/1975"),
                s("Tuyến đường vận tải chiến lược Trường Sơn (đường Hồ Chí Minh) được mở vào năm:", 'B',
                        "Ngày 19/5/1959, Trung ương Đảng quyết định thành lập Đoàn 559 mở đường Trường Sơn.",
                        "1954", "1959", "1965", "1973"),
                m("Chọn các chiến dịch diễn ra trong năm 1975:", "ABD",
                        "Chiến dịch Tây Nguyên, Huế - Đà Nẵng và Hồ Chí Minh diễn ra năm 1975; Hiệp định Pari kí năm 1973.",
                        "Chiến dịch Tây Nguyên", "Chiến dịch Huế - Đà Nẵng",
                        "Kí Hiệp định Pari", "Chiến dịch Hồ Chí Minh"));

        addQuiz(dia12, owner, "Địa lí 12: Địa lí tự nhiên Việt Nam",
                "Vị trí địa lí, địa hình, khí hậu, sông ngòi và đất đai.",
                s("Việt Nam nằm ở vị trí:", 'B',
                        "Việt Nam nằm ở phía Đông bán đảo Đông Dương, gần trung tâm khu vực Đông Nam Á.",
                        "phía Tây bán đảo Đông Dương", "phía Đông bán đảo Đông Dương",
                        "phía Bắc châu Á", "giữa Thái Bình Dương"),
                s("Đỉnh núi cao nhất Việt Nam là:", 'A',
                        "Phan Xi Păng (Fansipan) cao 3143 m, thuộc dãy Hoàng Liên Sơn.",
                        "Phan Xi Păng", "Ngọc Linh", "Tây Côn Lĩnh", "Bạch Mã"),
                s("Đồng bằng có diện tích lớn nhất Việt Nam là:", 'C',
                        "Đồng bằng sông Cửu Long rộng khoảng 40 nghìn km².",
                        "đồng bằng sông Hồng", "đồng bằng duyên hải miền Trung",
                        "đồng bằng sông Cửu Long", "đồng bằng Thanh Hóa"),
                s("Khí hậu nước ta mang tính chất:", 'D',
                        "Việt Nam nằm trong vùng nhiệt đới nên khí hậu nhiệt đới ẩm gió mùa.",
                        "ôn đới hải dương", "cận nhiệt đới khô", "xích đạo", "nhiệt đới ẩm gió mùa"),
                s("Biển ở phía Đông của Việt Nam có tên là:", 'B',
                        "Phía Đông nước ta là Biển Đông.",
                        "Biển Hoa Đông", "Biển Đông", "Biển Nhật Bản", "Biển Ôkhốt"),
                s("Dãy núi cao nhất Việt Nam là:", 'C',
                        "Hoàng Liên Sơn là dãy núi cao và đồ sộ nhất nước ta.",
                        "Trường Sơn Nam", "Con Voi", "Hoàng Liên Sơn", "Bạch Mã"),
                tf("Sông Hồng là một hệ thống sông lớn ở miền Bắc, bồi đắp nên đồng bằng sông Hồng.", true,
                        "Phù sa của sông Hồng bồi đắp nên đồng bằng châu thổ rộng lớn ở Bắc Bộ."),
                s("Gió mùa mùa đông ở miền Bắc nước ta có hướng chủ yếu là:", 'B',
                        "Gió mùa Đông Bắc thổi vào mùa đông gây ra thời tiết lạnh ở miền Bắc.",
                        "tây nam", "đông bắc", "đông nam", "tây"),
                s("Loại đất chiếm diện tích lớn nhất ở nước ta là:", 'D',
                        "Đất feralit chiếm khoảng 65% diện tích lãnh thổ, tập trung ở vùng đồi núi.",
                        "đất phù sa", "đất phèn", "đất mặn", "đất feralit"),
                m("Chọn các vùng có địa hình chủ yếu là đồng bằng:", "AC",
                        "Đồng bằng sông Hồng và đồng bằng sông Cửu Long là hai châu thổ lớn; Hoàng Liên Sơn là vùng núi, Tây Nguyên là các cao nguyên.",
                        "Đồng bằng sông Hồng", "Hoàng Liên Sơn",
                        "Đồng bằng sông Cửu Long", "Tây Nguyên"));

        addQuiz(toan12, owner, "Toán 12: Số phức và hình học không gian",
                "Số phức, thể tích các khối đa diện và khối tròn xoay.",
                s("Đơn vị ảo i thỏa mãn:", 'B',
                        "Theo định nghĩa, i² = −1.",
                        "i² = 1", "i² = −1", "i = −1", "i² = 0"),
                s("Mô-đun của số phức z = 3 + 4i bằng:", 'C',
                        "|z| = √(3² + 4²) = 5.",
                        "7", "1", "5", "25"),
                s("Số phức liên hợp của z = 2 − 3i là:", 'A',
                        "Số phức liên hợp của a + bi là a − bi, nên z̄ = 2 + 3i.",
                        "2 + 3i", "−2 + 3i", "−2 − 3i", "3 − 2i"),
                s("Thể tích khối chóp có diện tích đáy B và chiều cao h là:", 'D',
                        "V = (1/3)·B·h.",
                        "B·h", "(1/2)·B·h", "3·B·h", "(1/3)·B·h"),
                s("Thể tích khối lập phương cạnh a là:", 'B',
                        "V = a³.",
                        "a²", "a³", "3a", "6a²"),
                s("Thể tích khối trụ có bán kính đáy r và chiều cao h là:", 'A',
                        "V = πr²h.",
                        "πr²h", "2πrh", "(1/3)πr²h", "πrh"),
                s("Thể tích khối cầu bán kính R là:", 'C',
                        "V = (4/3)πR³.",
                        "4πR²", "πR³", "(4/3)πR³", "(1/3)πR³"),
                tf("Tổng của hai số phức liên hợp luôn là một số thực.", true,
                        "(a + bi) + (a − bi) = 2a là số thực."),
                s("Độ dài đường chéo của hình lập phương cạnh a là:", 'B',
                        "Đường chéo hình lập phương dài a√3.",
                        "a√2", "a√3", "2a", "3a"),
                m("Chọn các khối đa diện đều:", "AC",
                        "Khối lập phương và khối tứ diện đều là đa diện đều; khối trụ và khối nón là khối tròn xoay.",
                        "khối lập phương", "khối trụ", "khối tứ diện đều", "khối nón"));

        addQuiz(ly12, owner, "Vật lí 12: Sóng ánh sáng và lượng tử ánh sáng",
                "Giao thoa ánh sáng, tia hồng ngoại và tử ngoại, hiện tượng quang điện.",
                s("Hiện tượng nào chứng tỏ ánh sáng có tính chất sóng?", 'B',
                        "Giao thoa ánh sáng chỉ giải thích được bằng tính chất sóng.",
                        "hiện tượng quang điện", "hiện tượng giao thoa ánh sáng",
                        "hiện tượng phát xạ nhiệt electron", "hiện tượng phóng xạ"),
                s("Năng lượng của một phôtôn ánh sáng có tần số f là:", 'C',
                        "ε = h·f, với h là hằng số Plăng.",
                        "ε = h/f", "ε = f/h", "ε = h·f", "ε = h + f"),
                s("Trong thí nghiệm Y-âng về giao thoa ánh sáng, khoảng vân i được tính bằng:", 'A',
                        "i = λD/a.",
                        "i = λD/a", "i = λa/D", "i = aD/λ", "i = λ/(aD)"),
                s("Trong các bức xạ sau, bức xạ có bước sóng dài nhất là:", 'B',
                        "Tia hồng ngoại có bước sóng dài hơn ánh sáng nhìn thấy, tia tử ngoại và tia X.",
                        "tia X", "tia hồng ngoại", "tia tử ngoại", "ánh sáng nhìn thấy"),
                s("Giới hạn quang điện của một kim loại là:", 'D',
                        "Hiện tượng quang điện chỉ xảy ra khi bước sóng ánh sáng kích thích không lớn hơn giới hạn quang điện λ₀.",
                        "bước sóng nhỏ nhất của ánh sáng kích thích",
                        "tần số lớn nhất của ánh sáng kích thích",
                        "cường độ nhỏ nhất của chùm sáng kích thích",
                        "bước sóng dài nhất của ánh sáng kích thích gây ra hiện tượng quang điện"),
                s("Tốc độ ánh sáng trong chân không xấp xỉ bằng:", 'C',
                        "c ≈ 3·10⁸ m/s.",
                        "3·10⁶ m/s", "3·10⁷ m/s", "3·10⁸ m/s", "3·10⁹ m/s"),
                tf("Ánh sáng trắng qua lăng kính bị tán sắc thành dải màu biến thiên liên tục từ đỏ đến tím.", true,
                        "Đây là thí nghiệm tán sắc ánh sáng nổi tiếng của Niutơn."),
                s("Ánh sáng nhìn thấy có bước sóng trong khoảng:", 'B',
                        "Miền ánh sáng nhìn thấy khoảng từ 380 nm đến 760 nm.",
                        "100 nm đến 380 nm", "380 nm đến 760 nm",
                        "760 nm đến 10 μm", "1 mm đến 1 m"),
                s("Pin quang điện hoạt động dựa trên hiện tượng:", 'A',
                        "Pin quang điện biến đổi trực tiếp quang năng thành điện năng nhờ hiện tượng quang điện trong.",
                        "quang điện trong", "phóng xạ", "cảm ứng điện từ", "tán sắc ánh sáng"),
                m("Chọn các bức xạ thuộc vùng ánh sáng nhìn thấy:", "AC",
                        "Màu đỏ và màu lục nằm trong vùng nhìn thấy; tử ngoại và hồng ngoại thì không.",
                        "ánh sáng màu đỏ", "tia tử ngoại", "ánh sáng màu lục", "tia hồng ngoại"));

        addQuiz(hoa12, owner, "Hóa học 12: Kim loại, điện phân và ăn mòn",
                "Tính chất vật lí, dãy điện hóa, điện phân và bảo vệ kim loại khỏi ăn mòn.",
                s("Kim loại có độ cứng lớn nhất trong các kim loại là:", 'C',
                        "Crom (Cr) là kim loại cứng nhất.",
                        "Fe", "Cu", "Cr", "Na"),
                s("Kim loại có nhiệt độ nóng chảy cao nhất là:", 'A',
                        "Vonfram (W) nóng chảy ở khoảng 3410 °C.",
                        "W", "Fe", "Hg", "Al"),
                s("Kim loại có khối lượng riêng nhỏ nhất là:", 'D',
                        "Liti (Li) là kim loại nhẹ nhất.",
                        "Na", "K", "Mg", "Li"),
                s("Kim loại nào sau đây KHÔNG tan trong dung dịch HCl loãng?", 'B',
                        "Cu đứng sau H trong dãy điện hóa nên không đẩy được H₂ khỏi axit HCl loãng.",
                        "Zn", "Cu", "Fe", "Mg"),
                s("Điều kiện để xảy ra ăn mòn điện hóa là:", 'C',
                        "Cần hai điện cực khác bản chất, tiếp xúc trực tiếp hoặc gián tiếp và cùng tiếp xúc với dung dịch chất điện li.",
                        "chỉ cần một kim loại trong không khí khô",
                        "hai điện cực cùng bản chất",
                        "hai điện cực khác bản chất, tiếp xúc nhau và cùng nhúng trong dung dịch chất điện li",
                        "kim loại tiếp xúc với dung môi hữu cơ"),
                s("Phản ứng Fe + CuSO₄ → FeSO₄ + Cu chứng tỏ:", 'A',
                        "Fe khử được Cu²⁺ nên Fe có tính khử mạnh hơn Cu.",
                        "Fe có tính khử mạnh hơn Cu", "Cu có tính khử mạnh hơn Fe",
                        "Fe²⁺ có tính oxi hóa mạnh hơn Cu²⁺", "Cu²⁺ có tính khử mạnh hơn Fe"),
                tf("Nhôm hiđroxit Al(OH)₃ là hợp chất lưỡng tính.", true,
                        "Al(OH)₃ vừa tan trong axit mạnh vừa tan trong dung dịch kiềm mạnh."),
                s("Điện phân NaCl nóng chảy, ở catot (cực âm) thu được:", 'B',
                        "Ion Na⁺ nhận electron ở catot tạo kim loại Na.",
                        "Cl₂", "Na", "H₂", "NaOH"),
                s("Để bảo vệ vỏ tàu biển bằng thép, người ta gắn vào vỏ tàu (phần ngâm trong nước) các tấm kim loại:", 'D',
                        "Kẽm hoạt động mạnh hơn sắt nên bị ăn mòn thay, bảo vệ vỏ tàu (phương pháp điện hóa).",
                        "Cu", "Ag", "Sn", "Zn"),
                m("Chọn các kim loại kiềm:", "AC",
                        "Na và K là kim loại kiềm; Ca và Mg là kim loại kiềm thổ.",
                        "Na", "Ca", "K", "Mg"));

        addQuiz(anh12, owner, "Tiếng Anh 12: Ngữ pháp và đọc hiểu",
                "Câu điều kiện, thì hoàn thành, mệnh đề quan hệ, câu bị động và từ vựng.",
                s("If I ____ you, I would study harder.", 'B',
                        "Câu điều kiện loại 2 dùng 'were' cho mọi ngôi.",
                        "am", "were", "be", "being"),
                s("By the time we arrived, the film ____.", 'C',
                        "Hành động xảy ra trước một mốc trong quá khứ dùng quá khứ hoàn thành: had started.",
                        "started", "was starting", "had started", "has started"),
                s("She suggested ____ to the cinema.", 'A',
                        "Suggest + V-ing.",
                        "going", "to go", "go", "went"),
                s("Hardly had he arrived ____ it began to rain.", 'D',
                        "Cấu trúc đảo ngữ: Hardly had + S + V3 + when ...",
                        "than", "as", "that", "when"),
                s("The man ____ lives next door is a doctor.", 'B',
                        "Đại từ quan hệ thay cho người làm chủ ngữ: who.",
                        "whose", "who", "whom", "which"),
                s("The house ____ in 1990.", 'A',
                        "Câu bị động ở quá khứ đơn: was/were + V3.",
                        "was built", "built", "is built", "has built"),
                tf("The sentence 'Despite the rain, we went out.' is grammatically correct.", true,
                        "Despite + cụm danh từ, câu hoàn toàn đúng ngữ pháp."),
                s("I'm looking forward ____ you next week.", 'C',
                        "Look forward to + V-ing (to là giới từ).",
                        "to see", "seeing", "to seeing", "see"),
                s("Choose the word closest in meaning to 'beneficial':", 'B',
                        "Beneficial nghĩa là có lợi, tương đương helpful.",
                        "harmful", "helpful", "useless", "dangerous"),
                m("Select all the sentences in the passive voice:", "AC",
                        "The cake was eaten... và English is spoken here là câu bị động; hai câu còn lại là câu chủ động.",
                        "The cake was eaten by the children.", "She is reading a book.",
                        "English is spoken here.", "They are playing football."));

        addQuiz(sinh12, owner, "Sinh học 12: Tiến hóa và sinh thái",
                "Nhân tố tiến hóa, quần thể, quần xã và hệ sinh thái.",
                s("Nhân tố tiến hóa nào định hướng quá trình tiến hóa?", 'B',
                        "Chọn lọc tự nhiên làm thay đổi tần số alen theo một hướng xác định.",
                        "đột biến", "chọn lọc tự nhiên", "giao phối ngẫu nhiên", "yếu tố ngẫu nhiên"),
                s("Học thuyết tiến hóa bằng chọn lọc tự nhiên do ai đề xuất?", 'C',
                        "Đacuyn đề xuất học thuyết chọn lọc tự nhiên.",
                        "Lamac", "Menđen", "Đacuyn", "Moocgan"),
                s("Đơn vị tiến hóa cơ sở là:", 'D',
                        "Quần thể là đơn vị tiến hóa cơ sở của sinh vật.",
                        "cá thể", "loài", "quần xã", "quần thể"),
                s("Công thức biểu diễn cấu trúc di truyền của quần thể cân bằng Hacđi - Vanbec là:", 'A',
                        "p² + 2pq + q² = 1.",
                        "p² + 2pq + q² = 1", "p + q = 2", "p² − q² = 1", "p·q = 1"),
                s("Trong hệ sinh thái, sinh vật sản xuất là:", 'B',
                        "Thực vật, tảo, vi khuẩn quang hợp tổng hợp chất hữu cơ từ chất vô cơ.",
                        "động vật ăn thực vật", "thực vật và các sinh vật quang hợp",
                        "vi khuẩn phân giải", "động vật ăn thịt"),
                s("Hiệu suất sinh thái giữa hai bậc dinh dưỡng liên tiếp thường khoảng:", 'C',
                        "Chỉ khoảng 10% năng lượng được chuyển lên bậc dinh dưỡng kế tiếp.",
                        "1%", "5%", "10%", "50%"),
                tf("Quần xã là tập hợp các quần thể thuộc nhiều loài khác nhau cùng sống trong một không gian xác định.", true,
                        "Các quần thể trong quần xã gắn bó với nhau qua nhiều mối quan hệ sinh thái."),
                s("Địa y là kết quả của mối quan hệ giữa nấm và tảo, thuộc kiểu quan hệ:", 'B',
                        "Nấm và tảo cùng sống chung, cả hai đều có lợi, gọi là quan hệ cộng sinh.",
                        "kí sinh", "cộng sinh", "cạnh tranh", "ức chế - cảm nhiễm"),
                s("Chi trước của mèo và cánh của dơi là các cơ quan:", 'D',
                        "Có cùng nguồn gốc phôi nhưng thực hiện chức năng khác nhau nên là cơ quan tương đồng.",
                        "tương tự", "thoái hóa", "đồng quy", "tương đồng"),
                m("Chọn các nhân tố tiến hóa:", "ABC",
                        "Đột biến, chọn lọc tự nhiên và di - nhập gen đều là nhân tố tiến hóa; quang hợp không phải.",
                        "Đột biến", "Chọn lọc tự nhiên", "Di - nhập gen", "Quang hợp"));
    }

    // ============================ ĐẠI HỌC =============================

    private void seedUniversity(User owner, EducationLevel dh) {
        Subject ctdl = subject("Cấu trúc dữ liệu và giải thuật", "Cấu trúc dữ liệu và giải thuật", dh);
        Subject oop = subject("Lập trình hướng đối tượng", "Lập trình hướng đối tượng với Java", dh);
        Subject hdh = subject("Hệ điều hành", "Hệ điều hành căn bản", dh);
        Subject xstk = subject("Xác suất thống kê", "Xác suất và thống kê căn bản", dh);
        Subject web = subject("Lập trình web", "Lập trình web căn bản", dh);

        addQuiz(ctdl, owner, "Cấu trúc dữ liệu và giải thuật: Kiến thức nền tảng",
                "Độ phức tạp, ngăn xếp, hàng đợi, cây, đồ thị và các thuật toán sắp xếp.",
                s("Độ phức tạp thời gian của tìm kiếm nhị phân trên mảng đã sắp xếp là:", 'B',
                        "Mỗi bước loại đi một nửa số phần tử nên độ phức tạp là O(log n).",
                        "O(1)", "O(log n)", "O(n)", "O(n²)"),
                s("Hàng đợi (queue) hoạt động theo nguyên tắc:", 'A',
                        "Hàng đợi là FIFO: vào trước ra trước.",
                        "FIFO", "LIFO", "ngẫu nhiên", "ưu tiên theo giá trị lớn nhất"),
                s("Thêm một phần tử vào đầu danh sách liên kết đơn có độ phức tạp:", 'C',
                        "Chỉ cần đổi con trỏ đầu danh sách nên là O(1).",
                        "O(n)", "O(log n)", "O(1)", "O(n²)"),
                s("Duyệt cây nhị phân theo thứ tự giữa (inorder) là:", 'D',
                        "Inorder: duyệt cây con trái, rồi nút gốc, rồi cây con phải.",
                        "gốc, trái, phải", "trái, phải, gốc", "phải, gốc, trái", "trái, gốc, phải"),
                s("Độ phức tạp trung bình của thuật toán sắp xếp nhanh (quick sort) là:", 'A',
                        "Quick sort trung bình O(n log n), trường hợp xấu nhất O(n²).",
                        "O(n log n)", "O(n)", "O(n²)", "O(log n)"),
                s("Thuật toán duyệt theo chiều rộng (BFS) thường dùng cấu trúc dữ liệu:", 'B',
                        "BFS cần duyệt theo từng lớp nên dùng hàng đợi.",
                        "ngăn xếp", "hàng đợi", "cây nhị phân tìm kiếm", "bảng băm"),
                tf("Bảng băm (hash table) cho phép tra cứu một phần tử với thời gian trung bình O(1).", true,
                        "Khi hàm băm tốt, tìm kiếm, thêm và xóa đều trung bình O(1)."),
                s("Đồ thị vô hướng đầy đủ có n đỉnh thì có bao nhiêu cạnh?", 'C',
                        "Mỗi cặp đỉnh có một cạnh nên số cạnh là C(n, 2) = n(n − 1)/2.",
                        "n", "n²", "n(n − 1)/2", "2n"),
                s("Thuật toán duyệt theo chiều sâu (DFS) thường cài đặt bằng:", 'D',
                        "DFS dùng ngăn xếp tường minh hoặc đệ quy (ngăn xếp lời gọi).",
                        "hàng đợi", "hàng đợi ưu tiên", "bảng băm", "ngăn xếp hoặc đệ quy"),
                m("Chọn các thuật toán sắp xếp có độ phức tạp trung bình O(n log n):", "AC",
                        "Merge sort và heap sort là O(n log n); bubble sort và insertion sort là O(n²).",
                        "merge sort", "bubble sort", "heap sort", "insertion sort"));

        addQuiz(oop, owner, "Lập trình hướng đối tượng: Java căn bản",
                "Lớp, đối tượng, kế thừa, đa hình, trừu tượng và interface trong Java.",
                s("Từ khóa dùng để kế thừa một lớp trong Java là:", 'B',
                        "Một lớp con kế thừa lớp cha bằng từ khóa extends.",
                        "implements", "extends", "inherits", "super"),
                s("Từ khóa dùng để tạo một đối tượng mới trong Java là:", 'C',
                        "Ví dụ: Student s = new Student();",
                        "create", "make", "new", "object"),
                s("Phương thức khởi tạo (constructor) có đặc điểm:", 'A',
                        "Constructor có tên trùng tên lớp và không khai báo kiểu trả về.",
                        "tên trùng tên lớp và không có kiểu trả về",
                        "luôn trả về int", "phải là static", "chỉ được gọi một lần trong toàn chương trình"),
                s("Thành viên khai báo private chỉ có thể truy cập:", 'D',
                        "private giới hạn truy cập trong phạm vi lớp khai báo nó.",
                        "ở mọi lớp trong chương trình", "ở mọi lớp cùng gói",
                        "ở các lớp con", "bên trong chính lớp khai báo nó"),
                s("Tính đa hình (polymorphism) thể hiện ở chỗ:", 'B',
                        "Cùng một lời gọi phương thức có thể cho hành vi khác nhau tùy theo kiểu thực của đối tượng.",
                        "một lớp chỉ có một phương thức duy nhất",
                        "cùng một lời gọi phương thức có thể có hành vi khác nhau tùy đối tượng",
                        "dữ liệu được che giấu hoàn toàn", "chương trình chạy trên nhiều hệ điều hành"),
                s("Với lớp trừu tượng (abstract class), điều nào sau đây đúng?", 'C',
                        "Lớp trừu tượng không thể khởi tạo trực tiếp bằng new.",
                        "bắt buộc mọi phương thức đều trừu tượng", "có thể dùng new để tạo đối tượng",
                        "không thể khởi tạo trực tiếp", "không thể có phương thức khởi tạo"),
                tf("Một lớp trong Java có thể implements nhiều interface.", true,
                        "Java không đa kế thừa lớp nhưng cho phép cài đặt nhiều interface."),
                s("Nạp chồng phương thức (overloading) là:", 'A',
                        "Nhiều phương thức cùng tên trong một lớp nhưng khác danh sách tham số.",
                        "nhiều phương thức cùng tên nhưng khác danh sách tham số",
                        "lớp con định nghĩa lại phương thức của lớp cha",
                        "ẩn dữ liệu của lớp", "tạo nhiều đối tượng từ một lớp"),
                s("Khi khai báo biến với từ khóa final trong Java thì:", 'B',
                        "Biến final chỉ được gán giá trị một lần, sau đó không thể gán lại.",
                        "biến không thể được đọc", "không thể gán lại giá trị sau khi đã khởi tạo",
                        "biến tự động tăng dần", "biến chỉ dùng trong phương thức main"),
                m("Chọn các phát biểu đúng về interface trong Java:", "ACD",
                        "Interface không thể khởi tạo trực tiếp bằng new; ba phát biểu còn lại đúng.",
                        "có thể chứa các phương thức trừu tượng",
                        "có thể khởi tạo trực tiếp bằng new Interface()",
                        "một lớp có thể cài đặt nhiều interface",
                        "thường dùng để định nghĩa các hành vi mà lớp cần thực hiện"));

        addQuiz(hdh, owner, "Hệ điều hành: Tiến trình, bộ nhớ và tệp",
                "Tiến trình, lập lịch CPU, bế tắc, bộ nhớ ảo và đồng bộ hóa.",
                s("Chức năng chính của hệ điều hành là:", 'A',
                        "Hệ điều hành quản lý tài nguyên phần cứng và cung cấp môi trường để chạy chương trình.",
                        "quản lý tài nguyên phần cứng và tạo môi trường chạy chương trình",
                        "chỉ soạn thảo văn bản", "chỉ kết nối mạng", "chỉ bảo vệ chống virus"),
                s("Tiến trình (process) là:", 'C',
                        "Tiến trình là một chương trình đang được thực thi.",
                        "một tệp chương trình nằm trên đĩa", "một thiết bị ngoại vi",
                        "một chương trình đang được thực thi", "một thư mục chứa mã nguồn"),
                s("Trạng thái nào sau đây KHÔNG phải trạng thái cơ bản của tiến trình?", 'D',
                        "Các trạng thái cơ bản gồm sẵn sàng, đang chạy và chờ (bị chặn); không có trạng thái biên dịch.",
                        "Sẵn sàng (Ready)", "Đang chạy (Running)",
                        "Chờ (Waiting/Blocked)", "Đã biên dịch (Compiled)"),
                s("Thuật toán lập lịch CPU FCFS có nghĩa là:", 'B',
                        "FCFS (First Come First Served): đến trước được phục vụ trước.",
                        "tiến trình ngắn nhất chạy trước", "đến trước được phục vụ trước",
                        "tiến trình có độ ưu tiên cao nhất chạy trước", "chọn ngẫu nhiên tiến trình"),
                s("Bế tắc (deadlock) là tình trạng:", 'A',
                        "Các tiến trình chờ nhau giải phóng tài nguyên và không tiến trình nào chạy tiếp được.",
                        "các tiến trình chờ đợi lẫn nhau vô hạn vì tài nguyên bị giữ vòng tròn",
                        "CPU hoạt động hết công suất", "RAM bị đầy", "đĩa cứng bị hỏng"),
                s("Bộ nhớ ảo cho phép:", 'C',
                        "Bộ nhớ ảo dùng một phần đĩa làm bộ nhớ mở rộng, cho phép chạy chương trình lớn hơn RAM vật lý.",
                        "tăng dung lượng ổ đĩa", "tăng tốc độ CPU",
                        "chạy chương trình có kích thước lớn hơn RAM vật lý", "xóa dữ liệu tạm thời"),
                tf("Các luồng (thread) trong cùng một tiến trình chia sẻ không gian địa chỉ.", true,
                        "Các luồng dùng chung mã, dữ liệu và tài nguyên của tiến trình, nhưng có ngăn xếp riêng."),
                s("Hệ thống tệp ext4 thường được dùng trên hệ điều hành:", 'D',
                        "ext4 là hệ thống tệp phổ biến của Linux.",
                        "Windows", "macOS", "Android Go", "Linux"),
                s("Semaphore thường được dùng để:", 'B',
                        "Semaphore là cơ chế đồng bộ hóa việc truy cập tài nguyên dùng chung giữa các tiến trình.",
                        "nén dữ liệu", "đồng bộ hóa truy cập tài nguyên dùng chung",
                        "mã hóa tệp", "vẽ đồ họa"),
                m("Chọn các hệ điều hành:", "AC",
                        "Linux và Windows là hệ điều hành; MySQL là hệ quản trị cơ sở dữ liệu, Photoshop là phần mềm đồ họa.",
                        "Linux", "MySQL", "Windows", "Photoshop"));

        addQuiz(xstk, owner, "Xác suất thống kê: Kiến thức căn bản",
                "Xác suất, tổ hợp, kì vọng, phương sai và các số đặc trưng.",
                s("Xác suất của biến cố chắc chắn bằng:", 'B',
                        "Biến cố chắc chắn luôn xảy ra nên xác suất là 1.",
                        "0", "1", "0,5", "không xác định"),
                s("Gieo một đồng xu cân đối, xác suất xuất hiện mặt sấp là:", 'A',
                        "Có hai khả năng đồng khả năng nên xác suất là 1/2.",
                        "1/2", "1/3", "1/4", "1"),
                s("Gieo một con xúc xắc cân đối, xác suất xuất hiện mặt có số chấm chẵn là:", 'C',
                        "Có 3 mặt chẵn (2, 4, 6) trong 6 mặt nên xác suất là 3/6 = 1/2.",
                        "1/6", "1/3", "1/2", "2/3"),
                s("Hai biến cố A và B độc lập khi và chỉ khi:", 'D',
                        "A và B độc lập nếu P(A ∩ B) = P(A)·P(B).",
                        "P(A ∩ B) = 0", "P(A ∪ B) = P(A) + P(B)",
                        "P(A) = P(B)", "P(A ∩ B) = P(A)·P(B)"),
                s("Kì vọng của biến ngẫu nhiên rời rạc X nhận các giá trị xᵢ với xác suất pᵢ là:", 'B',
                        "E(X) = Σ xᵢ·pᵢ.",
                        "Σ pᵢ", "Σ xᵢ·pᵢ", "Σ xᵢ²", "max xᵢ"),
                s("Công thức tính phương sai của biến ngẫu nhiên X là:", 'C',
                        "Var(X) = E(X²) − [E(X)]².",
                        "E(X) − E(X²)", "E(X)²", "E(X²) − [E(X)]²", "E(X²) + [E(X)]²"),
                tf("Độ lệch chuẩn bằng căn bậc hai của phương sai.", true,
                        "σ = √Var(X)."),
                s("Có bao nhiêu cách chọn 2 người từ nhóm 5 người (không phân biệt thứ tự)?", 'D',
                        "C(5, 2) = 5!/(2!·3!) = 10.",
                        "5", "7", "20", "10"),
                s("Trung bình cộng của dãy số 2, 4, 6, 8 là:", 'A',
                        "(2 + 4 + 6 + 8)/4 = 5.",
                        "5", "4", "6", "20"),
                m("Chọn các đại lượng đo xu hướng trung tâm của dữ liệu:", "ABD",
                        "Trung bình, trung vị và mốt đo xu hướng trung tâm; phương sai đo độ phân tán.",
                        "Trung bình cộng", "Trung vị", "Phương sai", "Mốt (yếu vị)"));

        addQuiz(web, owner, "Lập trình web: HTML, CSS và JavaScript",
                "Các thẻ HTML cơ bản, định dạng CSS, JavaScript và giao thức HTTP.",
                s("HTML là viết tắt của:", 'A',
                        "HTML: HyperText Markup Language, ngôn ngữ đánh dấu siêu văn bản.",
                        "HyperText Markup Language", "High Text Machine Language",
                        "HyperTool Multi Language", "Home Text Markup Level"),
                s("Thẻ HTML nào dùng để tạo liên kết?", 'C',
                        "Thẻ <a> với thuộc tính href tạo siêu liên kết.",
                        "<link>", "<p>", "<a>", "<img>"),
                s("CSS dùng để:", 'B',
                        "CSS định dạng giao diện: màu sắc, bố cục, phông chữ.",
                        "xử lý dữ liệu trên máy chủ", "định dạng giao diện trang web",
                        "lưu trữ cơ sở dữ liệu", "gửi email"),
                s("Thuộc tính CSS dùng để đổi màu chữ là:", 'D',
                        "color đặt màu chữ; background-color đặt màu nền.",
                        "font-color", "text-color", "background-color", "color"),
                s("Từ khóa nào dùng để khai báo hằng số trong JavaScript (ES6)?", 'A',
                        "const khai báo hằng số không thể gán lại.",
                        "const", "var", "int", "define"),
                s("Kết quả của biểu thức typeof 'abc' trong JavaScript là:", 'B',
                        "Chuỗi văn bản có kiểu 'string'.",
                        "'text'", "'string'", "'char'", "'object'"),
                tf("JavaScript có thể chạy trực tiếp trong trình duyệt web.", true,
                        "Mọi trình duyệt hiện đại đều có sẵn bộ thực thi JavaScript."),
                s("Phương thức HTTP thường dùng để lấy dữ liệu từ máy chủ là:", 'C',
                        "GET dùng để đọc (lấy) tài nguyên, POST để gửi dữ liệu.",
                        "POST", "PUT", "GET", "DELETE"),
                s("Mã trạng thái HTTP 404 có nghĩa là:", 'D',
                        "404 Not Found: máy chủ không tìm thấy tài nguyên được yêu cầu.",
                        "lỗi máy chủ nội bộ", "yêu cầu thành công", "chuyển hướng",
                        "không tìm thấy tài nguyên"),
                m("Chọn các công nghệ dùng để xây dựng giao diện web:", "ACD",
                        "HTML, CSS và JavaScript là ba công nghệ giao diện; SQL dùng để truy vấn cơ sở dữ liệu.",
                        "HTML", "SQL", "CSS", "JavaScript"));
    }

    // ------------------------------------------------------------- hỗ trợ

    private EducationLevel findLevel(String code) {
        return em.createQuery("select l from EducationLevel l where l.code = :c", EducationLevel.class)
                .setParameter("c", code)
                .getResultStream().findFirst().orElse(null);
    }

    /** Tìm môn theo tên, chưa có thì tạo mới. */
    private Subject subject(String name, String description, EducationLevel level) {
        Subject existing = em.createQuery("select s from Subject s where s.name = :n", Subject.class)
                .setParameter("n", name)
                .getResultStream().findFirst().orElse(null);
        if (existing != null) {
            return existing;
        }
        Subject s = new Subject();
        s.setName(name);
        s.setDescription(description);
        s.setLevel(level);
        em.persist(s);
        return s;
    }

    private long countQuizzes() {
        return em.createQuery("select count(q) from Quiz q", Long.class).getSingleResult();
    }

    private boolean quizExists(String title) {
        Long n = em.createQuery("select count(q) from Quiz q where q.title = :t", Long.class)
                .setParameter("t", title)
                .getSingleResult();
        return n > 0;
    }

    /** Tạo đề + câu hỏi + đáp án (bỏ qua nếu đã có đề cùng tên). Độ khó: 4 câu đầu EASY, 4 câu giữa MEDIUM, còn lại HARD. */
    private void addQuiz(Subject subject, User owner, String title, String description, Q... qs) {
        if (quizExists(title)) {
            log.info("ExtraDataSeeder: đề '{}' đã có, bỏ qua.", title);
            return;
        }

        Quiz quiz = new Quiz();
        quiz.setTitle(title);
        quiz.setDescription(description);
        quiz.setUser(owner);
        quiz.setSubject(subject);
        quiz.setQuizVisibility(QuizVisibility.PUBLIC);
        quiz.setQuizStatus(QuizStatus.PUBLISHED);
        em.persist(quiz);

        for (int i = 0; i < qs.length; i++) {
            Q q = qs[i];
            Question question = new Question();
            question.setQuiz(quiz);
            question.setContent(q.content());
            question.setType(q.type());
            question.setExplanation(q.explanation());
            question.setDiff(i < 4 ? Difficulty.EASY : (i < 8 ? Difficulty.MEDIUM : Difficulty.HARD));
            question.setOrderIndex(i + 1);

            for (int j = 0; j < q.options().size(); j++) {
                QuestionOption o = new QuestionOption();
                o.setQuestion(question);
                o.setContent(q.options().get(j));
                o.setCorrect(q.correct().contains(j));
                o.setOrderIndex(j + 1);
                question.getOptions().add(o);
            }
            em.persist(question); // cascade ALL nên đáp án được lưu theo
        }
    }
}
