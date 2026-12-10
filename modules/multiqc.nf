process multiQC {
    container 'quay.io/biocontainers/multiqc:1.35--pyhdfd78af_2'
    label 'process_single'
    
    input:
    path qc_files
    path config_yaml

    output:
    path "multiqc_*"

    script:
    """
    multiqc  --config ${config_yaml} ${qc_files}
    """
}