process bowtie2Align {
    // bowtie2 2.5.5, samtools 1.25
    container 'community.wave.seqera.io/library/bowtie2_samtools:f1b94ac6724d2844'
    label 'process_medium'

    input:
    tuple val(sample_id), path(reads)
    path(index_folder)

    output:
    tuple val(sample_id), path("${sample_id}_host_removed_R{1,2}.fastq.gz"), emit: outfiles
    path("${sample_id}.bowtie2_host.log"), emit: log
    path("${sample_id}_align_mqc_versions.yml"), emit: versions

    script:
    """
    index=`find -L ./${index_folder} -name "*.rev.1.bt2" | sed "s/\\.rev.1.bt2\$//"`
    bowtie2 -x \$index \
            -1 ${reads[0]} \
            -2 ${reads[1]} \
            --threads ${task.cpus} \
            2> ${sample_id}.bowtie2_host.log \
            | samtools sort -n \
            | samtools fastq -f 13 \
                -1 ${sample_id}_host_removed_R1.fastq.gz \
                -2 ${sample_id}_host_removed_R2.fastq.gz \
                -0 /dev/null \
                -s /dev/null -
    cat <<-END_VERSIONS > ${sample_id}_align_mqc_versions.yml
    2. Host read removal (bowtie2):
        bowtie2: "\$(bowtie2 --version | head -n 1 | sed 's/.*version //')"
        samtools: "\$(samtools --version | head -n 1 | sed 's/samtools //')"
    END_VERSIONS
    """
}
