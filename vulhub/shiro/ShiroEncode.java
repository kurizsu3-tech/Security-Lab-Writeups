import javax.crypto.Cipher;
import javax.crypto.spec.IvParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.security.SecureRandom;
import java.util.Base64;

/**
 * Shiro rememberMe Cookie 加密工具（教学用）
 * 用法: java ShiroEncode <payload.ser> <key_base64>
 * 默认 key: kPH+bIxk5D2deZiIxcaaaA==
 *
 * Shiro 的 CookieRememberMeManager 流程：
 *   序列化对象 -> AES-CBC 加密（随机 IV）-> Base64 -> rememberMe Cookie
 *   解密时取 Cookie 前 16 字节当 IV，其余为密文
 */
public class ShiroEncode {
    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.err.println("用法: java ShiroEncode <payload.ser> <key_base64>");
            System.exit(1);
        }
        byte[] payload = Files.readAllBytes(Paths.get(args[0]));
        byte[] key = Base64.getDecoder().decode(args[1]);

        byte[] iv = new byte[16];                       // AES 块大小 16 字节
        new SecureRandom().nextBytes(iv);               // 每次随机，避免同明文同密文

        Cipher c = Cipher.getInstance("AES/CBC/PKCS5Padding");
        c.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(key, "AES"), new IvParameterSpec(iv));
        byte[] ct = c.doFinal(payload);

        byte[] out = new byte[iv.length + ct.length];   // rememberMe = IV || 密文
        System.arraycopy(iv, 0, out, 0, iv.length);
        System.arraycopy(ct, 0, out, iv.length, ct.length);
        System.out.println(Base64.getEncoder().encodeToString(out));
    }
}
