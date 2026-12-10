process bowtie2Build {
    container 'community.wave.seqera.io/library/bowtie2:2.5.5--66ecf4f1d79aa8d8'
    label 'process_medium'
    
    input:
    path host_fasta

    output:
    path "bw2_index", emit: index_folder

    script:
    """
    mkdir bw2_index
    bowtie2-build   ${host_fasta} \
                    bw2_index/${host_fasta.simpleName} \
                    --threads ${task.cpus}
    """
}
