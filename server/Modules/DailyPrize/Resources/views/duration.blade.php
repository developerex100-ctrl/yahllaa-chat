{{-- the base days field, which stays in the page (hidden) for a prize type without days: its count input is `required`, and a browser sends no form
     that holds an invalid hidden control (and says nothing). So the days are asked for only while this box is on screen --}}
@include('admin.fields.duration')
<script>
(function () {
    var sync = function () {
        document.querySelectorAll('.duration-field .duration-count').forEach(function (input) { input.required = input.offsetParent !== null; });
    };
    sync();
    if (!window.__dailyPrizeDays) {
        window.__dailyPrizeDays = true;
        document.addEventListener('click', function (e) {
            if (e.target.closest && e.target.closest('button[type=submit], input[type=submit]')) { sync(); }
        }, true);
    }
})();
</script>
