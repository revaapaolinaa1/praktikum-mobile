<?php
declare(strict_types=1);

require_once __DIR__ . '/config.php';

// CORS untuk Flutter Web port 3000
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';

if (in_array($origin, [
    'http://127.0.0.1:3000',
    'http://localhost:3000'
], true)) {
    header('Access-Control-Allow-Origin: ' . $origin);
    header('Vary: Origin');
}

header('Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');
header('Content-Type: application/json; charset=utf-8');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function jawab(int $status, mixed $data = null): never {
    http_response_code($status);
    if ($status !== 204) {
        echo json_encode($data, JSON_UNESCAPED_UNICODE);
    }
    exit;
}

function validasi(array $data): array {
    $wajib = ['nim', 'nama', 'prodi', 'fakultas', 'angkatan'];

    foreach ($wajib as $key) {
        if (!isset($data[$key]) || trim((string)$data[$key]) === '') {
            jawab(422, ['error' => "$key wajib diisi"]);
        }
    }

    $data['nim'] = trim((string)$data['nim']);
    $data['nama'] = trim((string)$data['nama']);
    $data['prodi'] = trim((string)$data['prodi']);
    $data['fakultas'] = trim((string)$data['fakultas']);

    foreach (['nim' => 20, 'nama' => 120, 'prodi' => 100, 'fakultas' => 100] as $key => $max) {
        if (mb_strlen($data[$key]) > $max) {
            jawab(422, ['error' => "$key terlalu panjang"]);
        }
    }

    $tahun = filter_var($data['angkatan'], FILTER_VALIDATE_INT);
    if (!$tahun || $tahun < 1901 || $tahun > (int)date('Y') + 1) {
        jawab(422, ['error' => 'Angkatan tidak valid']);
    }

    $data['angkatan'] = $tahun;

    return $data;
}

function simpanFoto(): ?string {
    if (!isset($_FILES['foto']) || $_FILES['foto']['error'] === UPLOAD_ERR_NO_FILE) {
        return null;
    }

    $file = $_FILES['foto'];

    if ($file['error'] !== UPLOAD_ERR_OK) {
        jawab(400, ['error' => 'Upload foto gagal']);
    }

    if ($file['size'] > 5 * 1024 * 1024) {
        jawab(422, ['error' => 'Ukuran foto maksimal 5 MB']);
    }

    $info = @getimagesize($file['tmp_name']);
    if ($info === false) {
        jawab(422, ['error' => 'File harus berupa gambar']);
    }

    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($file['tmp_name']);

    $ekstensi = [
        'image/jpeg' => 'jpg',
        'image/png' => 'png',
        'image/webp' => 'webp'
    ];

    if (!isset($ekstensi[$mime])) {
        jawab(422, ['error' => 'Format foto harus JPG, PNG, atau WEBP']);
    }

    $folder = __DIR__ . '/uploads/mahasiswa/';

    if (!is_dir($folder) && !mkdir($folder, 0755, true)) {
        jawab(500, ['error' => 'Folder upload tidak dapat dibuat']);
    }

    $namaFile = bin2hex(random_bytes(16)) . '.' . $ekstensi[$mime];

    if (!move_uploaded_file($file['tmp_name'], $folder . $namaFile)) {
        jawab(500, ['error' => 'Gagal menyimpan foto']);
    }

    return 'uploads/mahasiswa/' . $namaFile;
}

function hapusFoto(?string $path): void {
    if (!$path || !str_starts_with($path, 'uploads/mahasiswa/')) {
        return;
    }

    $file = __DIR__ . '/' . $path;

    if (is_file($file)) {
        unlink($file);
    }
}

$method = $_SERVER['REQUEST_METHOD'];
$idRaw = $_GET['id'] ?? null;

if ($idRaw !== null && (!ctype_digit((string)$idRaw) || (int)$idRaw < 1)) {
    jawab(400, ['error' => 'ID tidak valid']);
}

$id = $idRaw === null ? null : (int)$idRaw;

try {
    $pdo = database();

    // READ
    if ($method === 'GET') {
        $q = trim($_GET['q'] ?? '');

        if ($id !== null) {
            $stmt = $pdo->prepare('SELECT * FROM mahasiswa WHERE id = ?');
            $stmt->execute([$id]);
            $row = $stmt->fetch();

            if (!$row) {
                jawab(404, ['error' => 'Mahasiswa tidak ditemukan']);
            }

            jawab(200, $row);
        }

        if ($q !== '') {
            $stmt = $pdo->prepare(
                'SELECT * FROM mahasiswa
                 WHERE nim LIKE ? OR nama LIKE ?
                 ORDER BY id DESC'
            );
            $stmt->execute(["%$q%", "%$q%"]);
            jawab(200, $stmt->fetchAll());
        }

        $rows = $pdo->query(
            'SELECT * FROM mahasiswa ORDER BY id DESC'
        )->fetchAll();

        jawab(200, $rows);
    }

    // CREATE dan UPDATE menggunakan multipart/form-data
    // UPDATE menggunakan POST dengan _method=PUT
    if ($method === 'POST') {
        $aksi = strtoupper($_POST['_method'] ?? 'POST');

        $data = validasi($_POST);
        $fotoBaru = simpanFoto();

        if ($aksi === 'POST') {
            if ($id !== null) {
                hapusFoto($fotoBaru);
                jawab(400, ['error' => 'POST tidak menggunakan ID']);
            }

            $stmt = $pdo->prepare(
                'INSERT INTO mahasiswa
                (nim, nama, prodi, fakultas, angkatan, foto)
                VALUES (?, ?, ?, ?, ?, ?)'
            );

            $stmt->execute([
                $data['nim'],
                $data['nama'],
                $data['prodi'],
                $data['fakultas'],
                $data['angkatan'],
                $fotoBaru
            ]);

            jawab(201, [
                'message' => 'Mahasiswa berhasil ditambahkan',
                'id' => (int)$pdo->lastInsertId()
            ]);
        }

        if ($aksi === 'PUT') {
            if ($id === null) {
                hapusFoto($fotoBaru);
                jawab(400, ['error' => 'ID diperlukan untuk edit']);
            }

            $cek = $pdo->prepare('SELECT foto FROM mahasiswa WHERE id = ?');
            $cek->execute([$id]);
            $lama = $cek->fetch();

            if (!$lama) {
                hapusFoto($fotoBaru);
                jawab(404, ['error' => 'Mahasiswa tidak ditemukan']);
            }

            $fotoFinal = $fotoBaru ?? $lama['foto'];

            $stmt = $pdo->prepare(
                'UPDATE mahasiswa SET
                nim=?, nama=?, prodi=?, fakultas=?, angkatan=?, foto=?
                WHERE id=?'
            );

            $stmt->execute([
                $data['nim'],
                $data['nama'],
                $data['prodi'],
                $data['fakultas'],
                $data['angkatan'],
                $fotoFinal,
                $id
            ]);

            if ($fotoBaru !== null) {
                hapusFoto($lama['foto']);
            }

            jawab(200, ['message' => 'Mahasiswa berhasil diperbarui']);
        }

        hapusFoto($fotoBaru);
        jawab(405, ['error' => 'Metode tidak didukung']);
    }

    // DELETE
    if ($method === 'DELETE') {
        if ($id === null) {
            jawab(400, ['error' => 'ID diperlukan']);
        }

        $stmt = $pdo->prepare('SELECT foto FROM mahasiswa WHERE id = ?');
        $stmt->execute([$id]);
        $row = $stmt->fetch();

        if (!$row) {
            jawab(404, ['error' => 'Mahasiswa tidak ditemukan']);
        }

        $hapus = $pdo->prepare('DELETE FROM mahasiswa WHERE id = ?');
        $hapus->execute([$id]);

        hapusFoto($row['foto']);

        jawab(200, ['message' => 'Mahasiswa berhasil dihapus']);
    }

    jawab(405, ['error' => 'Metode tidak didukung']);

} catch (PDOException $e) {
    if (($e->errorInfo[1] ?? null) === 1062) {
        jawab(409, ['error' => 'NIM sudah terdaftar']);
    }

    error_log($e->getMessage());
    jawab(500, ['error' => 'Gangguan database pada server']);
}
