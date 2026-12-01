process multiQC {
    container 'quay.io/biocontainers/multiqc:1.35--pyhdfd78af_2'
    input:
    path json_reports

    output:
    path "multiqc_report.html", emit:  html_multiqc_report
    path "multiqc_data", emit:  multiqc_data

    script:
    """
    multiqc .
    """
}