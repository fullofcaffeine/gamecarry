import java.io.PrintStream;
import java.security.DigestInputStream;
import java.security.MessageDigest;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

/** Reads a ZIP file from the standard input, so it can never use the list at the end. */
class FrontToBack {
  public static void main(String[] args) throws Exception {
    PrintStream out = new PrintStream(System.out, true, "UTF-8");
    byte[] block = new byte[65536];
    try (ZipInputStream zip = new ZipInputStream(System.in)) {
      for (ZipEntry entry; (entry = zip.getNextEntry()) != null; ) {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        DigestInputStream content = new DigestInputStream(zip, digest);
        while (content.read(block) >= 0) {}
        StringBuilder line = new StringBuilder();
        for (byte value : digest.digest()) line.append(String.format("%02x", value));
        out.println(line + " " + entry.getName());
      }
    }
  }
}
