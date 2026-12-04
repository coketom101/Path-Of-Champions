import com.android.apksig.*;
import java.io.*;
import java.nio.file.*;
import java.security.*;
import java.security.cert.*;
import java.util.*;

// Minimal stand-in (tools/android/make_mini_sdk.sh) for the SDK's apksigner: "sign --ks K --ks-pass pass:P --ks-key-alias A [--min-sdk-version N] apk" and "verify apk".
public class Signer {
  public static void main(String[] a) throws Exception {
    if (a.length == 0 || a[0].equals("--version")) { System.out.println("0.9-mini (apksig 2.3.0, v2 scheme)"); return; }
    String ks = null, pass = "android", alias = null; int minSdk = 24; String apk = a[a.length - 1];
    for (int i = 1; i < a.length - 1; i++) {
      switch (a[i]) {
        case "--ks": ks = a[++i]; break;
        case "--ks-pass": pass = a[++i].replaceFirst("^pass:", ""); break;
        case "--ks-key-alias": alias = a[++i]; break;
        case "--min-sdk-version": minSdk = Integer.parseInt(a[++i]); break;
        default: break;
      }
    }
    File f = new File(apk);
    if (a[0].equals("verify")) {
      ApkVerifier.Result r = new ApkVerifier.Builder(f).build().verify();
      System.out.println(r.isVerified() ? "Verifies" : "DOES NOT VERIFY: " + r.getErrors());
      if (!r.getSignerCertificates().isEmpty()) {
        byte[] d = MessageDigest.getInstance("SHA-256").digest(r.getSignerCertificates().get(0).getEncoded());
        StringBuilder sb = new StringBuilder(); for (byte b : d) sb.append(String.format("%02x", b));
        System.out.println("Signer #1 certificate SHA-256 digest: " + sb);
      }
      System.exit(r.isVerified() ? 0 : 1);
    }
    KeyStore store;
    try { store = KeyStore.getInstance("JKS"); store.load(new FileInputStream(ks), pass.toCharArray()); }
    catch (Exception e) { store = KeyStore.getInstance("PKCS12"); store.load(new FileInputStream(ks), pass.toCharArray()); }
    if (alias == null) alias = store.aliases().nextElement();
    PrivateKey key = (PrivateKey) store.getKey(alias, pass.toCharArray());
    List<X509Certificate> certs = new ArrayList<>();
    for (java.security.cert.Certificate c : store.getCertificateChain(alias)) certs.add((X509Certificate) c);
    // v2 only: apksig 2.3.0's v1 signer needs JDK internals that newer JDKs removed. Fine for minSdk 24+.
    if (minSdk < 24) throw new IllegalArgumentException("v2-only signing needs minSdk 24 or newer");
    File out = new File(apk + ".signed");
    new ApkSigner.Builder(List.of(new ApkSigner.SignerConfig.Builder("CERT", key, certs).build()))
        .setInputApk(f).setOutputApk(out).setMinSdkVersion(minSdk).setV1SigningEnabled(false).setV2SigningEnabled(true).build().sign();
    Files.move(out.toPath(), f.toPath(), StandardCopyOption.REPLACE_EXISTING);
    System.out.println("Signed");
  }
}
