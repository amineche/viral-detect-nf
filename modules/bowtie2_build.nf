process bowtie2Build {
    container 'community.wave.seqera.io/library/bowtie2:2.5.5--66ecf4f1d79aa8d8'
    input:
    path host_fasta

    output:
    path "${host_fasta.simpleName}*.bt2", emit: index

    script:
    """
    bowtie2-build   ${host_fasta} \
                    ${host_fasta.simpleName} \
                    --threads ${task.cpus}
    """
}
