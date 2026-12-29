# Execute dans Android, pendant la preparation de l'image : compile le coeur d'Android corrige (corriger.sh) comme l'original, avec la meme liste de methodes utiles.
cd /mnt/halktest; I=/apex/com.android.art/bin; J=/system/framework/services.jar; echo "== services"; echo "BCP $BOOTCLASSPATH"; ls $I
$I/profman --dump-classes-and-methods --profile-file=$J.prof --apk=services-origine.jar --dex-location=$J > profil.txt; wc -l profil.txt; $I/profman --create-profile-from=profil.txt --apk=$J --dex-location=$J --reference-profile-file=services.prof; ls -la services.prof
compile(){ echo "-- $*"; $I/dex2oat64 --dex-file=$J --dex-location=$J --oat-file=/mnt/halktest/services.odex --oat-location=/system/framework/oat/x86_64/services.odex --compiler-filter=speed-profile --profile-file=/mnt/halktest/services.prof --instruction-set=x86_64 --runtime-arg -Xms64m --runtime-arg -Xmx512m -j2 "$@" 2>&1 | tail -5; ls -la services.odex; [ -s services.odex ]; }
P='--class-loader-context=PCL[/system/framework/com.android.location.provider.jar]'
logcat -c; compile "$P" --app-image-file=/mnt/halktest/services.art || compile "$P" || compile "$P" --compiler-filter=speed || compile
logcat -d | grep -iE 'dex2oat|libc *:|DEBUG|Check fail|F [a-z]' | tail -60; ls -la services.*
