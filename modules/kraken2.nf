process kraken2Classify {
    container 'community.wave.seqera.io/library/kraken2:2.17.2--29bd42d1014ad0e4'
    label 'process_medium'

    input:
    tuple val(sample_id), path(reads)
    path(kraken2_db)
    val(confidence)
    val(save_output)

    output:
    tuple val(sample_id), path ("${sample_id}.kraken2.report.txt"), emit: report
    tuple val(sample_id), path ("${sample_id}.kraken2.classified.txt"), optional: true, emit: classified
    path("${sample_id}_kraken2_mqc_versions.yml"), emit: versions

    script:
    def output_opt = save_output ? "${sample_id}.kraken2.classified.txt" : "/dev/null"
    """
    kraken2 --db ${kraken2_db} \
            --threads ${task.cpus} \
            --paired \
            --confidence ${confidence} \
            --report ${sample_id}.kraken2.report.txt \
            --output ${output_opt} \
            --use-names \
            ${reads[0]} \
            ${reads[1]}
    cat <<-END_VERSIONS > ${sample_id}_kraken2_mqc_versions.yml
    3. Taxonomic screening (kraken2):
        kraken2: "\$(kraken2 --version | head -n 1 | sed 's/.*version //')"
    END_VERSIONS
    """
}