#!/vendor/bin/sh
# Keeps what pstore holds about a boot that did not end cleanly.
#
# pstore (ramoops) has the kernel console of the previous boot and the kernel's
# panic records, but only in RAM: the console is replaced by the next boot and
# everything is lost with the power. The whole-system stop and reset of
# 2026-12-19 left nothing to read because the phone was restarted again (and
# reset to factory state) before anything was copied. DropBox keeps only the
# last part of the console for three days.
#
# At every boot: one line in history.txt (boot reason, did the previous boot
# end with the kernel's restart / power-off message, new panic records). When
# the previous boot did not end cleanly or there is a new panic record, the
# console, the pmsg log and the records are copied (gzip) to a numbered
# directory. The 12 newest are kept (at most about 3 MB).
D=/data/vendor/ef60_bootlog
P=/sys/fs/pstore
umask 027
[ -d "$D" ] || exit 0

seq=$(cat $D/seq 2>/dev/null)
seq=$((${seq:-0} + 1))
echo $seq > $D/seq

if [ ! -e $P/console-ramoops-0 ]; then
    clean=none   # no record: the RAM lost power, or a first boot
elif tail -n 3 $P/console-ramoops-0 | grep -qE "reboot: (Restarting system|Power down)"; then
    clean=yes
else
    clean=no
fi

# panic records stay in RAM over reboots: take the ones not saved yet
new=""
for f in $P/dmesg-ramoops-*; do
    [ -e "$f" ] || continue
    s=$(md5sum < "$f" | cut -c1-32)
    grep -q "$s" $D/saved.md5 2>/dev/null && continue
    new="$new $f"
    echo "$s" >> $D/saved.md5
done

last=$(tail -n 1 $P/console-ramoops-0 2>/dev/null | cut -c1-110)
echo "$seq $(date '+%Y-%m-%d %H:%M:%S') reason=$(getprop ro.boot.bootreason) mode=$(getprop ro.bootmode) prev_clean=$clean records=$(echo $new | wc -w) kernel=$(uname -r) last=[$last]" >> $D/history.txt

if [ "$clean" = no ] || [ -n "$new" ]; then
    o=$D/$(printf %05d $seq)
    mkdir -p $o
    [ -e $P/console-ramoops-0 ] && gzip -c $P/console-ramoops-0 > $o/console-ramoops-0.gz
    [ -e $P/pmsg-ramoops-0 ] && gzip -c $P/pmsg-ramoops-0 > $o/pmsg-ramoops-0.gz
    for f in $new; do
        gzip -c $f > $o/${f##*/}.gz
    done
    log -p w -t ef60-bootlog "previous boot kept in $o (clean end: $clean, panic records:$new)"
fi

n=$(ls -d $D/[0-9]* 2>/dev/null | wc -l)
while [ $n -gt 12 ]; do
    rm -rf "$(ls -d $D/[0-9]* | sort | head -n 1)"
    n=$((n - 1))
done
for f in history.txt saved.md5; do
    if [ "$(wc -l < $D/$f 2>/dev/null)" -gt 500 ]; then
        tail -n 300 $D/$f > $D/$f.new && mv $D/$f.new $D/$f
    fi
done
exit 0
