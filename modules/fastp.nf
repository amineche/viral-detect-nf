process fastpQC {
    container 'quay.io/biocontainers/fastp:1.4.0--h43da1c4_0'
    label 'process_medium'
    
    input:
    tuple val(sample_id), path(reads)

    output:
    tuple val(sample_id), path("${sample_id}_filtered_R{1,2}.fastq.gz"), emit: outfiles
    path "${sample_id}_qc_report.html", emit:  html_report
    path "${sample_id}_qc_report.json", emit:  json_report
    
    script:
    """
    fastp   -i ${reads[0]} \
            -I ${reads[1]} \
            -o ${sample_id}_filtered_R1.fastq.gz \
            -O ${sample_id}_filtered_R2.fastq.gz \
            -w ${task.cpus}\
            --detect_adapter_for_pe \
            --dont_eval_duplication \
            --length_required 35 \
            --qualified_quality_phred 17 \
            --unqualified_percent_limit 15 \
            --n_base_limit 15 \
            --low_complexity_filter \
            --complexity_threshold 30 \
            --html ${sample_id}_qc_report.html \
            --json ${sample_id}_qc_report.json
    """
}