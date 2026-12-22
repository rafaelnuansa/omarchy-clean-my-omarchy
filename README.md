# Clean My Omarchy

Ikon di bar Omarchy yang membuka modal untuk membersihkan sistem.

- **Sampah**: cache lama, tong sampah, cache yay dan pacman, log sistem, paket yatim.
- **Aplikasi**: daftar paket pacman/AUR dan Flatpak menurut ukuran; "Hapus" membuka terminal untuk konfirmasi.
- **Performa**: pemakaian memori dan disk, profil daya, mode gaming (dipulihkan saat dimatikan).

## Pasang

    omarchy plugin validate ~/.config/omarchy/plugins/rafael.cleanmyomarchy
    omarchy-shell shell rescanPlugins
    omarchy bar put rafael.cleanmyomarchy --section right

## Pakai

Klik ikon sapu di bar. `Esc` atau klik di luar kartu untuk menutup.

## Dependensi

Omarchy 4.6+, `pacman-contrib` (paccache), `power-profiles-daemon`, polkit. `flatpak` dan `yay` opsional.

## Uji

    ./test.sh

## Hapus

Matikan mode gaming dulu, lalu:

    omarchy plugin remove rafael.cleanmyomarchy
