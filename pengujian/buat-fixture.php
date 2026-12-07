<?php
// Membuat berkas uji (gambar/dokumen) di pengujian/fixtures/. Jalankan: php buat-fixture.php
$dir = __DIR__ . '/fixtures';
@mkdir($dir, 0777, true);

function gambar(int $w, int $h) {
    $im = imagecreatetruecolor($w, $h);
    for ($i = 0; $i < 40; $i++) {
        imagefilledellipse($im, rand(0, $w), rand(0, $h), rand(10, 80), rand(10, 80), imagecolorallocate($im, rand(0, 255), rand(0, 255), rand(0, 255)));
    }
    return $im;
}
$im = gambar(320, 320);
imagejpeg($im, "$dir/foto.jpg", 85);
imagepng($im, "$dir/foto.png");
imagegif($im, "$dir/foto.gif");
file_put_contents("$dir/teks.txt", "Ini berkas teks, bukan gambar.\n");
file_put_contents("$dir/palsu.jpg", "bukan gambar walau berekstensi jpg");
// PDF minimal yang valid
file_put_contents("$dir/bukti.pdf", "%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 200]>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF\n");

// JPEG dengan ukuran tepat (data tambahan setelah penanda akhir JPEG tetap terbaca sebagai JPEG)
$dasar = file_get_contents("$dir/foto.jpg");
foreach (['1_9mb' => 1.9, '2_1mb' => 2.1, '6mb' => 6.0] as $nama => $mb) {
    $target = (int) round($mb * 1024 * 1024);
    file_put_contents("$dir/foto_$nama.jpg", $dasar . str_repeat("\0", max(0, $target - strlen($dasar))));
}
foreach (glob("$dir/*") as $f) {
    printf("%-22s %10d byte\n", basename($f), filesize($f));
}
